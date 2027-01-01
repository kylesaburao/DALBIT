--[==[
MOONLIGHT (달빛) — PLACE README
===============================
This script holds the place's context: the design language, the spatial plan,
the binding decisions, the build workflow and the open items. It contains no
code and is disabled. It is long: before exploring or changing the place, read
this opening, sections 1 to 4 and 17, and every numbered section the task
touches, each in full, never the whole file at once. Keep it current when a
change affects what it describes.

Companion files (outside the place, in the project folder k-bbq-roblox/):
  plans/sky-junction-c3.png   plan sheet: main floor, lower floor, section A-A
  plans/render_plan.py        source of truth for every plan coordinate; it
                              redraws the sheet and prints the clearance and
                              walkability checks
  studio/context/context_plan.py
                              source of truth for every context value
                              (skyline, own tower, air taxis); it prints
                              the context checks and exports ContextPlan
  studio/context/district_plan.py, skygarden_plan.py
                              sources of truth for the ground district
                              (section 23) and the garden layout SKY
                              GATE's park is built from (SkyGardenPlan,
                              which tools/rs/seoul-facades reads; section
                              24); each prints its checks and exports its
                              plan
  reference-images/           the client's architectural reference photos


1. CONCEPT
----------
Experience   A hangout with light roleplay and working Korean BBQ tables that
             players order from.
Setting      Seoul, year 2100. The restaurant fills a two-floor structural
             "sky junction": it stands in junction storey J of the megatall
             GUST, 2,000 to 2,092 studs above the street
             (docs/detail-notes/64/rust-facades.md item 8, "Full 92"). Other
             megatalls stand at eye level.
Tone         Quiet future. Technology is invisible; the future shows through
             structural scale, impossible spans, walls clad in GUST's own
             stone, steel and oak, the 2100 skyline and distant air
             traffic. No neon, no holograms,
             no sci-fi surfaces. One exception (phase 5g, the user): the
             Sky Garden's lit ceiling art, a mosaic in many colours, matte
             by day and Neon at night only (section 27), for that ceiling
             only. One exception (brief 42 answers 54 and 63, the user):
             the Seoul towers' megaframe edges and the stadium rig's
             strips, Neon in Tower white, and (brief 56 answer 10 and
             item 62) the stadium wall's white lines: on its forks, in
             its base's lit grooves, its band, its louvres' edges, under
             its ring beam and arch, up its inner piers, and on the
             towers' base rings; the tower lines and the wall's lines run
             with the stadium's show (sections 7 and 9), for those lines
             only.
Identity    Korean identity is subtle and abstracted: proportion, materials,
             rhythm. No literal motifs.
Brand        MOONLIGHT (달빛, "moonlight"): one house, three venues, one evening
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
Walls        MOONLIGHT's outside is a room of GUST's junction storey (brief
             66; docs/detail-notes/66/gust-room-design.md): the inner wall
             of GUST's hall, made of what GUST's court-side glass wall is
             made of at its levels: a stone base that steps down into the
             park as sitting steps on the west and north-west, a steel band
             at the main floor, an oak upper band with a warm line under
             the ceiling. The view glass stays clear, with nothing in front
             of it but steel caps on its mullions; the corridor's two ends
             open onto gust-hall's bridges (sections 3, 5, 18).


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
World        The Build constructs in Kit.world's space (plan x -> +X, plan y
             (north) -> -Z, plan z -> Kit.Y0 + z, Kit.Y0 = 0; section 17) and
             its last step sets the Building on the building frame
             (Kit.Building, studio/build/BuildingFrame.luau): plate point
             (68, 134), on GUST's axis, stands at site (1460.116, 231.491),
             turned yaw -30.928 degrees (counter-clockwise from plan +x, a
             positive turn about world +Y), with plate z = 0 at world Y 12.
             The street is world Y -2,000, so the lower floor (the datum) is
             2,012 above it and the main floor 2,032, inside storey J
             (2,000 to 2,092). Plate terms (x east, y north, z up) stay the
             plate's own; world coordinates come through the frame
             (BuildingFrame.toWorld).
Doors        All 10 high (DOOR_H) but the lift doors, 8.5 (LIFT_DOOR_H,
             landing and car; the lobby wall fills their openings over it).
             Widths: 14 sliding openings (portal, east wing),
             12 double doors (core lift lobby on both floors, glass bar), 8
             (club flush and inner doors, service lift, fire stair, kitchen),
             6 (the two UMBRA bookcase doors, the four restroom doors), 5
             (lift doors).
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
Mega-decks        12 deep, above and below the junction. Their bodies and
                  the main slab's edge stand Kit.Room.CladIn in from the
                  plate edge, behind the walls' cladding (section 18,
                  Room), with no edge bands. Tower floors continue above
                  and below.
Heights (z)       -12 deck bottom | 0 lower floor | 16 lower ceiling |
                  20 main floor | 44 oak rafts | 68 soffit | 80 deck top.
Main floor        One 48-stud volume under the soffit. Dining zones are
                  defined by floating oak-slat rafts at +44 (24 above the
                  main floor).
Lower floor       16 clear. HWA has solid perimeter walls inside the facade:
                  no views; the facade's panes in front of them are TowerOak
                  panels (Kit.Room.Finish.Oak). ECLIPSE (north and east
                  facades) and UMBRA (east and south) have no wall behind
                  the facade: their glass is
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
                  the wordmark: a dark-stone plate with "달빛 MOONLIGHT" in
                  brass, centred on x 55, 6.5 above the floor. East of it
                  the host desk stands flush against the core (x 76-82): a
                  6 x 2.5 dark-stone block 3.6 high on a recessed kick, a
                  brass line along its front's top edge, the same wordmark
                  plate on its front, a small brass 화 HWA plate on its
                  west end; on top a reservation tablet on a brass stand,
                  a pen pot, a stone bowl of mints, a brass call bell and a
                  walnut holder of oak-bound menus (G8). The service lift
                  opens west into the kitchen's door on the main floor and
                  north toward the communal counter on the lower floor.
Lift lobby        Graphite architraves round the lift doors (the call panels and
                  displays at them are LiftBuild's); two walnut benches
                  facing across the lobby (slats on dark stone plinths),
                  on each lift wall's last pier (between the middle and
                  north doors, under the west wall's directory board),
                  clear of the call panel on the first pier,
                  a walnut-slat console with a pale stone top and a white
                  moon jar on its middle under the floor number, a walnut
                  planter with a pale stone lip and bamboo in each back
                  corner on the other floors; on the main floor the
                  console runs to the west wall, the fire door east of
                  it, and the north-east corner holds the vitrine
                  (6c-design decision 27, brief 25 item 6; Kit.LiftHall
                  VITRINE_*): a dark
                  stone plinth on a kick under a pale stone top at the
                  console's height, and on it a glass case in a fine
                  brass frame on its open west and south sides, lined
                  in walnut against the cladding, under a walnut cap
                  at the lift door heads' line; inside, the top and two
                  pale stone shelves carry six empty anchors, two a
                  level (Kit.Profile.Display: Display Lift, Index 1 to
                  6 from the top level's north, each with its Room),
                  that DalbitProfile's Displays fills with the night's
                  featured items, and a SHOP prompt at the west glass's
                  middle opens the MOON panel's SHOP;
                  on the south wall the directory, over the console
                  the floor number, by the fire stair door its plate and an
                  exit sign (section 15). Korean modern (brief 15 item
                  27, Kit.LiftHall, Core.floor, house passenger halls
                  including 152): a dark stone wainscot to knee height
                  (WAINSCOT_H, the planters' height) with walnut slats
                  over it to the ceiling, HWA's slatted screens' section
                  and pitch, flush with the wainscot's face; the lift
                  doors in their architraves, their displays and the call
                  panels set into the slats in dark reveals (REVEAL);
                  the core's concrete face behind its slats on a matte
                  black backing. A walnut slat ceiling of deep battens
                  along the hall, four of its slots glowing (Glow) with
                  the hall's fill. On the end wall over the console a
                  walnut-framed backlit hanji panel (Kit.LiftHall.Console
                  names each floor's layout, with the lower console at
                  152), and on the MoonFloors (150 and 151) the moon
                  jar (Build/Moon, Kit.Moon.LiftHall, 64
                  cells, about 437 parts; section 5) in its stainless
                  bezel above the floor number, its upper base disc carrying
                  the hall's Moon light. Lit dramatic and dim (brief 13
                  items 23, 24): mostly dark under the slots' faint fill
                  (the Kit's darkest floor value shared among them) and an interior
                  zone that darkens the ambient (section 9,
                  "Interiors"), on a polished pale stone floor, with
                  tight warm spots, shadowed, each in a small glowing
                  downlight disc under the ceiling slats: one on each
                  lift door and the floor in front of it, one on the
                  floor number, one on the directory (main and lower
                  lobbies; brief 19 item 15), one on the moon jar and
                  one on each planter.
                  The vitrine glows on its own: a diffuser under its cap
                  with its LiftVitrineGlow light (the planter spot's
                  Brightness 3, Range with the hall's floor at REACH of it,
                  no shadows) shining down through the case and its glass
                  (CaseGlass) to a pool on the floor round its plinth,
                  standing in for the planter's spot it replaced (brief 25
                  answer 5).
                  The exit sign glows on its own (Neon), and LiftBuild's
                  call panels and displays are lit.
Host side         In front of the wordmark the waiting lounge (WAIT_LOUNGE):
                  an oatmeal sofa against the core with an armchair at each
                  end of an A7 table on slim legs, on a rug. Over the
                  lounge's front hangs the hanji lantern wordmark (L5): four
                  oak posts and three rings of rails round lit hanji,
                  lettered on its north and south faces: "달" over "빛" in
                  the upper panel, "MOON" over "LIGHT" in the foot panel
                  (brief 19 item 14, the user: two lines, this lantern
                  only, so the English reads across the hall; every other
                  wordmark keeps one line), at the wordmark's pixels per
                  stud (LANTERN_PPS) and clear of the corner posts, its
                  foot on the wall datum (WALL_DATUM, one board
                  band over the door heads). A stud east of the host desk,
                  against the core, the meat display fridge (MEAT_FRIDGE,
                  G3): a stainless and glass vitrine with its glow and
                  shelves of beef and pork cuts on trays. Round the corner on the
                  core's west face the coffee and tea bar (COFFEE_BAR, C9):
                  a reeded oak front with a cognac leather bumper, a brass
                  kick plate and line (C2), an espresso machine and grinder,
                  a kettle, tea tins and cups, an ice well, a glass washer
                  and a speed rail (C3), a two-tap tower whose taps carry
                  two invented brands, 한빛 HANBIT and 구름 GURUM (C4), and a
                  brass-framed bevelled mirror (C5). Over the bar the living
                  wall (G6): clumps of planting in plant tones on a grid in
                  a dark bronze frame, over a board-formed trough with a
                  brass line and a hidden washer. On the core's east face,
                  facing core-side dining, the lit wine wall (WINE_WALL,
                  G7): a glass cellar of six bays on a dark-stone plinth
                  under a bronze cap, oak shelves of lying bottles before a
                  back glow, a bronze frame and mullions over the glass;
                  the route north past it stays 12.0.
Core south face   From the wall datum to two bands under the soffit, a
                  hanji field: the translucent cream
                  hanji in an oak grid of 6 x 3 cells across the core's 48,
                  lit from behind by glow sheets. In it, on the entry axis
                  over the core door, the moon (the user, item 23.3) in
                  its 16-square bay, centred 32 above the main floor (its
                  bay's foot on the rafts' line 24): a moon jar
                  (Build/Moon, below) in its bezel, sized (MOON_R, about
                  7.47) so the bezel stops MOON_CLEAR inside the bay's
                  oak members, on a dark mount, its Moon light
                  shining from its face like the light shaft's (section
                  8's third round form); no glass in front of it. The
                  four grid cells it covers are one bay, dark behind the
                  moon.
The moon          Build/Moon.build(parent, centre, radius, facing, front,
                  use), the one constructor for every moon (the hall's and
                  G's through Hall.moonField; the lift halls'): a Joseon
                  white porcelain moon jar (dalhangari) seen face on and
                  glowing, the user's Korean interpretation of the moon
                  (brief 15 item 33). studio/build/moon_plan.py paints it
                  and quantizes it into MoonPlan (generated; its checks
                  print PASS), every value in Kit.Moon: a milky glaze
                  drifting between milk-white and ivory, cool grey-blue
                  where it pools toward the foot, a faint apricot kiln
                  blush and a warm stain (colours sampled from museum
                  photographs, named in the generator's header), a
                  faint crackle one tone darker (on the 96-cell plan
                  only: coarser plans read it as cobbles), a faint join
                  round the belly, and the maria as soft shadows about
                  two tones under the glaze (NASA's LROC map, heavily
                  blurred: no craters, no rays); 8 tones. The outline is
                  two base discs, the jar's halves (Kit.Moon.Upper and
                  Lower, off centre by a percent or two of the radius),
                  each in its plan tone, the lower COPLANAR_SET inside
                  the upper at both ends; their round rims are the
                  gently lopsided edge. Round it, the bezel (brief 15
                  item 35): a slim mounting ring in the lift doors' dark
                  brushed stainless (Kit.Finish.MoonBezel), a disc round
                  each half Kit.Moon.BezelW (half the lift architrave)
                  wider, so its width is even round the lopsided
                  outline; its face Kit.Moon.BezelD behind the bases'
                  faces, its back as far in front of theirs, no two of
                  the four discs on one plane. A caller sizes the moon
                  by Kit.Moon.radius(extent), the radius whose bezel
                  reaches extent (Kit.Moon.reach). Tiles: greedy
                  rectangles of one tone over the cells wholly inside a
                  half, all faces in one plane. A plan is a number of
                  cells across, so a moon's part count is its plan's at
                  any radius: 32 cells 186 parts, 48 315, 64 437, 96
                  1,060 (the bases and the bezel's two discs
                  included). The hall's
                  moon uses Kit.Moon.Hall (96 cells), the lift halls'
                  Kit.Moon.LiftHall (64). Neon (the section 9
                  exception), each tone times its use's Scale;
                  Kit.Moon.Material SmoothPlastic shows the tones as they
                  are. No collision, touch or shadow; unlocked, art with
                  a light. The joints gate exempts the tiles from the
                  pairing (a mosaic, not runs) and keeps their faces in
                  the coplanar check; studio/gates/tests/moon_test.py
                  builds every plan offline.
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
                  the booth's gear on it (HallGear, Kit.HallGear: two
                  players and a two-channel mixer at 2 x real plan size and
                  1.4 x real height, the cables behind them and headphones
                  on the console; each a Model of its own, named from
                  Kit.HallGear.Names.Model, with self-lit SurfaceGui screens
                  that carry a black Backing frame for a client to draw
                  over; nothing in them collides, and nothing enters the
                  keep-outs at Plan.DJ_SPOT and the console's front out to
                  Plan.DJ_FRONT, each up to avatar height), on a 1-stud
                  plinth that also carries the DJ's spot, and a 12-high
                  dark speaker slab on each side. Mix-driven light fixtures
                  (HallLights, Kit.HallLights): 6 HallCan SpotLight cans in
                  the soffit (3 x 2 grid), a lit kerb strip along each
                  inner kerb in 8 segments (16 in all) with a Segment
                  attribute counting from the booth outward, a wash in the
                  kick recess with 2 HallBoothWash SurfaceLights, and the
                  hanji field's panels tagged with the attribute
                  Kit.HallLights.Names.Panel. All are built at rest
                  (Kit.HallLights.Rest of the light's Kit.Light brightness,
                  StripRest transparency for the strips); the client
                  HallPulse (DalbitPlayer) drives them from the player mix or
                  the house track. Snapshot.elements gives one count and checksum
                  row per gear and light Model, so a deploy's expected diff
                  is the units that changed. Either side of the DJ, between the speakers and
                  the channels, a window bar ledge on the south glass with
                  3 stools (LEDGES_HALL). In the water (G5): two seokdeung,
                  concrete stone lanterns with a flickering fire, near each
                  channel's ends (CHANNEL_LANTERNS), lotus pads and flowers
                  floating between the cubes, and over each channel a
                  near-clear ripple sheet (K2). No pebbles: the water is
                  opaque. At the channels' heads (y 92-94) two board-formed
                  head planters (HALL_PLANTERS) with a brass line round the
                  rim, low planting, a small tree and a fern at each end;
                  north of the void, beside the top of the stair, three
                  dark-stone plinths with celadon vases (VASE_PLINTHS).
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
                  landing (GUARD_JOINT_W y 62, GUARD_JOINT_E y 65). A brass
                  cap rail runs along the top of every stair guard
                  (CAP_RAIL_W, twice the glass, so it overhangs each face by
                  half a glass, 0.15); a warm Glow nosing lines the top of
                  every riser. Over the turn hangs the landing pendant: five
                  opal globes (balls 1.6 across) on brass rods from a canopy
                  plate under the soffit, the lowest a door's height over
                  the main floor, the others round it each a step higher,
                  lit in the lowest and the highest. Plates at the stair's
                  top and foot name the floors (section 15).
Light shaft       A tall slot (x 62-74, y 64-90) between the flights, from
                  the lower floor to the soffit: a cream lantern inside a
                  glass skin. It anchors the void and lights it: a
                  SurfaceLight on each side of the lantern glows through the
                  skin.
Lounge            South-west of the hall, west of the water: one group
                  (LOUNGE_Y 52) of low oatmeal sofas on oak plinths facing
                  each other across a low oak table with a small brass lamp
                  (its light in the cream shade), on a rug, long axis
                  north-south, leaving a 12-wide lane along the water.
                  North of it a bare
                  angular tree, about 14 high, on a dark-stone plinth 6
                  square; north of the tree the restroom block.
Restrooms         Against the west glass north of the lounge (RR_BLOCK_MAIN
                  x 3-20, y 75-106), 6.0 off column A2, its doors on the
                  12.6 lane along the water: a black-stone block LOBBY_H
                  (14) high, the lift lobby's compression height under the
                  48-tall hall, with its own ceiling and a cap with a brass
                  line. Two rooms split by a shared wall, the men's south
                  and the women's north, each 15.4 x 14.3 inside: a 6-wide
                  working swing door by the shared wall (DoorSwing, one
                  ProximityPrompt; it swings a quarter turn into the room,
                  so the room stays private) with a brass casing and
                  threshold; three stalls (5 x 4.77) along the west wall,
                  dark-stone partitions and walnut doors parked ajar, a WC
                  in each; an 8.4 aisle; on the door wall a dark-stone
                  vanity with two pale stone vessel basins and brass taps
                  under a backlit mirror; pale stone linings and ceiling, a
                  downlight. Beside each door a brass plate (section 15).
                  Each room's aisle and vanity front are width-6 walk
                  targets.
Open kitchen      West of the core (x 6-36, y 134-168), under its own oak
                  raft; the full kitchen (H2-H6) inside its plan
                  footprints. Stainless counters with work tops 3.6 high on
                  recessed kicks: the west counter is the cooking line
                  (griddle, range, a second range with two steaming
                  stockpots, griddle, set in its top with burners, a grease
                  lip, knob rails and doors, fridge doors with displays
                  either side) under a black trough hood hung from the
                  raft; the island (x 16-28, y 145-157): over its south
                  half the end-grain oak butcher's block with a knife block
                  (H5), over its north half the dish pit (H4: a hood-type
                  dishwasher between two rack stacks, the sink), a pot rack
                  hung over it; the pass along the north side, open above
                  its top to north dining, with a heat-lamp gantry (6
                  lamps), a ticket rail and printer (H2); along the south
                  side the glass butcher display facing the hall (x 12-34:
                  stainless body, glass front and top to 4 high, trays of
                  meat, a recessed glow strip) between 4-high stainless
                  counter-wall pieces, and behind it a meat rail of hanging
                  cuts over the aisle, above head height (H5). A 4-high
                  stainless upstand fills the strip between the west glass
                  and the counters (x 3.3-6), so the strip behind the
                  lounge dead-ends there. On the east wall's inside face:
                  the two stainless shelves above head height south of the
                  door are the pantry (H3: onggi jars of gochujang and
                  doenjang, rice sacks, seasoning tins), north of them a
                  dummy walk-in door with its strip curtain and parked
                  leaf (decor: staff areas are phase 6), and a wall-hung
                  hand sink by the kitchen door. The kitchen is reached
                  only through its 8-wide door from the service lift; its
                  aisles are 6.0 (west), 7.2 (east; 6.8 by the parked door
                  leaf) and 7.0 either side of the island.
Dining zones      Each under an oak raft, laid out from Plan's DINING_*
                  tuples (render_plan.py) and built by Build.Dining; mixed
                  2- and 6-seat tables, staggered, with booths and
                  banquettes on the glass (item 7).
                  North dining, under two rafts with their joint at x
                  84-88: 6-seat booths back to back at both glass ends (two
                  on the west glass, the first flush with the kitchen
                  pass's north face, and two on the portal glass from y
                  172); row 1 (y 182) a 2-top and five 6-tops; row 2 (y
                  200) staggered half a pitch, with 2-tops either side of
                  the raft joint and at its east end; and the banquette, a
                  built-in oak bench on the north glass (y 233-237) with
                  oatmeal cushions and a low back level with the table
                  tops, seating four 6-tops on their glass side, chairs on
                  the room side.
                  South dining (the hall, east of the water): three 6-seat
                  booths back to back on the portal glass and three 6-tops
                  west of them (x 118).
                  Core-side dining (between core and portal, north of the
                  centre column): the floor-seating platform (G4,
                  DINING_PLATFORM x 106-143.5, y 146-166), one riser high,
                  an oak deck with brass nosings, holding two 6-seat
                  sobans (DINING_SOBANS) with grills and hoods, a floor
                  cushion at each place (A16), and byeongpung at its portal
                  end and between the sobans (A17); the wine wall stands 12
                  west of it.
                  The east wing: below. Window bar ledges (item 9): walnut
                  counters on the glass with a brass foot rail and square
                  counter stools with backs facing the view, on the hall's
                  south glass beside the DJ and the wing's east glass.
                  Four walnut service stations (STATIONS), one per area:
                  north on the core's blank north face, south and
                  core-side on the portal glass, the wing's at its north
                  end on the portal glass. Built-in seating and stations
                  stand GLASS_FURNITURE_SET (0.5) off the glass, clear of
                  the mullions. A raft wraps any ring column inside it (A3
                  and B3 in the north rafts, C1-C3 in the east wing) with a
                  square cut-out 2 clear of the column face, an oak fascia
                  and a recessed brass line. 45 grill places in all,
                  numbered 1 to 45 (L2) and each set with the full setting
                  (item 7; no food or drink, item 36), a bud vase on the
                  2-tops; with the terrace's six (numbered on, 46 to 51) and
                  the lower floor's (52 to 64, section 6) they are section
                  11's grill tables.
Wind portal       Open-air passage x 144-200, open at the north and south
                  ends, wind moving through, oak-slat soffit with recessed
                  linear lights above. Entered through a 14-wide sliding
                  opening in the interior glass (y 90-104), on the lane
                  between south dining and the centre column. Six terrace
                  grills run along the west glass 12 off it, with a break on
                  the opening's line, at the main floor's tier (section 12;
                  every other chair with a folded charcoal wool throw), a
                  patio heater at each grill's unseated end (HEATERS) and a
                  string of lights over each grill's row from glass line to
                  glass line (section 9); lawn with three oak-and-fabric
                  cabanas in the middle, each dressed (J6: its drapes tied
                  back to the posts, floor cushions, a low table with soju,
                  glasses and a teapot, a lantern, a small oak fan in its
                  top band), and between the two northern cabanas a low
                  game table (GAME_TABLE: a baduk board on a soban) with
                  four floor cushions; along the east, 11 board-formed
                  concrete planter troughs (bays of up to 16 with 2-wide
                  paved gaps; 3 high with a brass top line, low grass and
                  one multi-stem angular tree each; pines in the two bays
                  flanking the openings' break, PINE_BAYS; in the bay south
                  of them, HERB_BAY, rows of herbs inside an oak edge round
                  its tree), with a wide break opposite both openings; at
                  both ends five oak loungers with cream cushions, an
                  upholstered back and a rolled towel, two square umbrellas
                  in the gaps between them, and a long dark-stone bench,
                  facing out to the open ends. At each end a glass
                  balustrade, nothing over it, runs from the interior
                  glass to a steel gate post, with an oak lean rail on its
                  inside that ends on the post's face
                  (Kit.Room.LeanRailEnd) and one telescope against it (the
                  TELESCOPES outside Kit.Room.Gate). East of that post the
                  corridor's end is open Kit.Room.GateClear clear (the
                  primary-route width) to a second post on the end
                  mullion: Kit.Room.Gate, the main floor's way out onto
                  gust-hall's bridge. Under the opening a deck piece
                  (Kit.Room.Deck: oak boards on a steel frame, in the
                  bridge's own sections) runs Kit.Room.Deck.Out out from
                  the plate edge, between two guards in the bridge
                  guard's section (Kit.Room.Guard: a clear pane under a
                  steel rail), and the bridge's deck and guards butt
                  them. Titanium cap plates on the posts, titanium clamps
                  where the panes meet them and a steel threshold on the
                  boards (Kit.Room.Detail). The updraft catches a player
                  who falls past the ends under the deck (section 32).
                  The terrace drinks cart (phase 6b2, decisions 25, 29,
                  59; Plan CART_*, x 178.4-191, y 36-46): just north of
                  the south bench, an aisle off it, its back to the
                  planters, facing west to the loungers and the view; a
                  2100 pojangmacha stall in brass and black. A black
                  counter (CART_COUNTER, 4 deep) under a black-stone top
                  in a brass edge, a brass line and foot rail on its guest
                  face, with a glass-front fridge under each end of the
                  top (soju north, toward the door; makgeolli south), two
                  tiers of bottles in two rows behind the glass; two
                  brass tea urns with taps and a steaming broth pot with
                  its ladle on the top's back half; the order tablet's
                  place at the top's north end on the guest edge (a brass
                  pad and the TabletPlace Attachment: tagged
                  DalbitTabletPlace, Place "Cart", Key "Cart_1", Name
                  "DRINKS CART", turned as the stools' sitters face, its
                  SeatList the stools' Seats, named by Build.placeSeats;
                  Kit.Food.Table, Kit.Cart); a gabled
                  black frame on brass shoes with brass collars, the
                  eaves CART_HEADROOM over a standing head, under an
                  oatmeal canopy with valances and a hidden warm light
                  under its ridge (CartCanopy); two counter stools in
                  charcoal wool on the guest side, standing off the
                  counter (CART_STOOL_X), the players' (the NPC parties
                  leave them: Kit.Npc.Unseated). Behind the counter, in
                  the 4.5-wide strip against the planters (CART_STRIP), the
                  cart's bartender (HOUSE LIFE).
East wing         Glass dining pavilion x 200-240, entered from the portal
                  through a 14-wide sliding opening (y 104-118), under one
                  continuous oak raft (x 204-236, y 4-236) that wraps
                  columns C1-C3 (the user, item 23.2; amends F9): on the
                  portal glass a built-in oak banquette in two runs,
                  broken at the opening and at C2, seating eight 6-tops on
                  their glass side, chairs on the room side; eight 2-tops
                  down the column line (x 223.5); on the east glass the
                  window bar, two walnut ledges broken round C1-C3 with 34
                  stools facing the city; the service station at the north
                  end.
Facade            Full-height glass between mullions, each capped outside
                  in steel (section 18, Room), with no fins. Inside
                  each bay (I10) a black-stone sill at the glass's foot,
                  stopping where a piece stands against the glass, and
                  under the soffit a dark bronze shade pocket with a rolled
                  oatmeal blind.
Wall detail       Walnut slat panelling on a matte black backing (I2)
                  between a black-stone skirting and a brass cap (I3) on
                  the core's faces where the hall builds nothing (up to the
                  wall datum) and on the kitchen's walls facing the hall
                  and the passage, with brass door casings, and an oak
                  crown round the core under the soffit;
                  door hardware (I4); on the nine main-floor columns a
                  black-stone base and two brass bands, one on the wall
                  datum (I5); ceiling services on a grid under the rafts and
                  the soffit (I6: sprinklers, diffusers, speakers,
                  detectors); brass thresholds across the openings (I9);
                  flush inlays across both sliding openings and a mat in a
                  brass ring before the core door.


6. LOWER FLOOR (0)
------------------
Stair foot        The east flight lands north of the void. The underside of
                  the west flight and the +10 landing is walkable (headroom
                  9+, 8 under the landing's edge guards), so from the foot
                  you walk under the stair straight to
                  the bar; 12-wide walkways also run around both sides.
Glass bar         South of the stair, x 42-94, y 5-40, smoked-bronze glass
                  (BarGlass, SmokedBronze: brief 21 item 11) on three sides
                  to the ceiling, double glass door (x 48-60) under the west
                  flight, in line with the walk-under lane from the stair
                  foot; both leaves park inside east of the door. On the
                  walkway side the door has a brass portal frame with a
                  warm Glow line in its reveal and a backlit "BAR" plaque
                  over it (BarPortal, brief 21 item 12). 12 clear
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
                  COMMUNAL_STOOL_PITCH 4) at SEAT_Z, facing it. The trench
                  grills as eleven sections (Kit.Grills; brief 22 item 7),
                  one per NPC seat group (SeatGroups.rows over
                  Kit.Npc.CommunalRun): an invisible Part on the grate
                  tagged DalbitGrill (GrillKey Communal_1 to 11 west to
                  east, GrillSize Trench) holding its seats (a Seats
                  ObjectValue to a SeatList Folder) and its tablet's place
                  (TabletAt, on the south edge); each setting piece carries
                  SettingOf, its section's GrillKey. Both lanes
                  are 13.4 (core to the south stools, north stools to the
                  room fronts). A place at every stool; no food or drink
                  on the counter or the grate (item 36).
Bar lounge        East of the stair: seven horseshoe booths (LOUNGE_GROUPS,
                  brief 20), six south of the centre column in two columns
                  and one north of it, each open toward its nearest route
                  (LOUNGE_BOOTH_OPEN), so 12-wide routes stay open to the
                  communal counter, the private rooms and the club; 6
                  between stacked booths. Each booth (Fitout.horseshoe) is
                  a 270-degree charcoal-wool banquette (HwaSeat) on a
                  walnut plinth (LowerSeat), five seats on radial seams,
                  brass piping (HwaTrim) on the seat front and the back's
                  top, upholstered end arms, in straight mitred facets
                  (HORSESHOE_FACET), round a dark-stone round low table
                  (HwaTop, LOUNGE_BOOTH_TABLE_R) on a walnut pedestal; a
                  brass lamp toward the opening, candles, a menu, a soju
                  bottle and a tumbler per seat. NPCs take the back seats
                  from the opening and slide round (SeatGroups' ring).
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
                  (DECISIONS 5c2-6). West room 1 (WEST_RESTROOM_ROOM) holds
                  the lower restroom pair (Restrooms, below). Every table
                  is a detailed grill table with Korean modern chairs in
                  walnut and charcoal wool; its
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
                  back walls. A full setting on every table.
                  Each furnished room has one hidden downlight by its
                  table or between its two (ROOM_DOWNLIGHTS, RoomDown: a
                  dim warm fill, item 25), its hoods still the brightest
                  pools; north room 4 has one over each bay either side
                  of column B3, each over its table's end nearest the
                  column. North rooms 1-4 and the soban room can be booked
                  at the host desk (brief 29; section 14, HOUSE LIFE, "Host
                  desk"): a booked room's screens glow warm and its door
                  plates carry the booker's name. The door plates
                  (Rooms.DoorPlates, DECISIONS b29-plates-2 and -5): six
                  blank brass house plates (SignPlate, a one-line sign
                  plate's height, SIGN_T thick, decor) over the spans of
                  NORTH_DOOR_PLATES and WEST_DOOR_PLATES, centred PLAQUE_Z
                  up, each tagged DalbitDoorPlate with Room = its
                  Kit.Party.Rooms id. North room 1's is on the wall stub
                  east of its opening, on the wall's corridor face; the
                  others (north rooms 2 and 3, north room 4 at each
                  doorway, the soban room) are in the plane of the screen
                  frame's corridor face, over a panel, their jamb end at
                  the stile by the walk-in gap.
Open floor        Two 4-seat grill tables (HWA_OPEN_TABLES, (102, 26) and
                  (137, 150), long axis x), as the rooms' tables, their
                  hoods on rods from the lower ceiling.
Table numbers     Brief 22 item 33 (the user: "Number them"): every lower
                  grill place with a number plate (the full spread's, L2)
                  carries its digits (Dining.numberPlate), running on from
                  the terrace's, 52 to 64, in plan order (init's
                  lowerNumbers): the open floor's tables south to north,
                  then the private rooms along their fronts from the
                  south-west, the west rooms' places south to north (the
                  soban in its room's place) and the north rooms' west to
                  east. The communal trench's sections have no number
                  plate and no number.
HWA extras        The dry-aging cabinet (AGING_CABINET: a lit case with a
                  salt-brick wall and cuts) and the soju fridge
                  (SOJU_FRIDGE) on the core's south face west of the core
                  door, the kimchi fridge (KIMCHI_FRIDGE), four slatted screens
                  (HWA_SCREENS), five planters (HWA_PLANTERS), three wall
                  shelf runs (HWA_SHELVES) with onggi, ceramics and books,
                  and at the stair foot the flush brass floor inlay
                  "화 HWA" (HWA_INLAY), reading upright to guests coming
                  down the stair.
HWA decor         Brief 21 (zone HwaDecor, its props, and Build/Ink): wrap
                  benches round A1 (COL_BENCH_ARCS, 30-135) and B1, an L of
                  bench round a corner table in each of B2's inside corners
                  (COL_CROSS_BENCHES, COL_CROSS_CORNERS), drink ledges
                  (COL_LEDGE_ARCS, COL_CROSS_LEDGES; walnut on charcoal), all
                  off the cladding's face; nine hanging scrolls with ink
                  landscapes and calligraphy in Hangul built from jamo
                  strokes (SCROLL_LINES: 달빛아래, 밝은달밤, 달이뜬다,
                  보름달빛; COL_ART_PANELS, WEST_NOOK_PANEL), each with its
                  picture light; the tea
                  alcove under the landing (TEA_ALCOVE platform, TEA_SOBAN,
                  four cushions, a brass lamp, a tea set); the art screen at
                  the stair foot (ART_SCREEN, a byeongpung painted with an
                  ink landscape under the moon, its picture light on the
                  core); the west nook at A2 (ledges, two standing
                  high-tops, two cognac wing chairs with side tables and
                  reading lamps, library shelving with a ladder); A1's
                  lounge pocket (two cognac wing chairs face to face across
                  a round low table, a floor lamp). Every seat floats off
                  the walls (rules.md).
HWA detail        Walnut panelling on the private rooms' back walls (the
                  bar-lounge wall stays bare), skirting standing proud of
                  it (SKIRTING_D) and a crown; cladding on the columns in
                  HWA (A1, A2, A3, B1, B3, B2); thresholds at the
                  doorways, the UMBRA door's included; pulls on the
                  glass-bar door's leaves; three exit signs
                  (HWA_EXIT_SIGNS, the house's one exit sign,
                  Circulation.exitSign, hung from the ceiling on rods)
                  and a staff-only sign.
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
                  12-wide door facing south onto the stair foot, with the
                  main floor's lobby pieces (section 5) without the fire
                  stair's plate and the vitrine: its console on the
                  axis, a planter in each back corner.
Restrooms         The lower pair fills west room 1 (x 5-36, y 40-72;
                  WEST_RESTROOM_ROOM, DECISIONS 5c2-8) inside the room's
                  walnut shell: a new walnut front on the room's line (x
                  36) with two 6-wide swing doors facing the open floor
                  west of the stair, 12.0 from the west flight's line, and
                  inside two rooms as the main floor's (section 5), each
                  30.2 x 14.8 inside, three stalls 5 x 4.93, the men's south
                  and the women's north. The room's west wall is the
                  perimeter wall; its cove and the A1 pocket's shelves on
                  its south wall stay.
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
                  on it (two CDJs, a mixer with four headphone cue buttons
                  between its knob rows and channel faders, a laptop on a
                  stand, headphones, cable runs; the row's near side
                  EQUIP_INSET in from the console's DJ edge, Club.djGearSite,
                  its touch points Club.djGearPoints) and a booth monitor at
                  each end;
                  the DJ behind it with their back to the glass, before an
                  LED wall of white panels (CLUB_LED_WALL); a detailed
                  speaker stack (cabinets, grilles, woofer cones) closing
                  each end so guests cannot walk behind, a blue laser
                  emitter on top of each (CLUB_LASERS); four more hung
                  under a slim black bar between the stacks' tops
                  (CLUB_LASERS_BOOTH); a haze machine
                  between the north stack and the console (CLUB_HAZE) and
                  one on the club floor in front of the south stack
                  (CLUB_HAZE_FLOOR), so the south gap between that stack and
                  the console is the B2B DJs' way into the booth.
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
                  partition west of the booths (VIP_RESTROOM_DOOR). In the
                  open floor between the booths and the rail stools, a
                  small dance spot: the VIP dance inlay (CLUB_VIP_DANCE,
                  x 178-194, y 105-113), eight 4-stud white LED tiles
                  (ClubLine, VIP_DANCE_TILE) set flush in the ledge's top
                  with dark joints, a dancer's spot on each
                  (CLUB_VIP_DANCE_SPOTS); aisles of at least 6 keep round
                  it to the booths, the stools and the restroom door.
                  ClubRig pulses it on the music (section 13). This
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
                  it). From inside UMBRA each reads as a door (5c3-29,
                  amending U8): a gold casing on the wall up its latch jamb
                  and across its head (none on the hinge side, where the
                  leaf parks; the jamb clear of the leaf's sweep), a gold
                  push plate and pull bar on the leaf, and a hidden
                  DoorFaceSpot aimed at its shut face (item 30); a swing door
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
                  (A7) with a gold rim and big 4 x 4 velvet club
                  lounge chairs (CLUB_CHAIR_HALF 2: 0.8 arms, a back below
                  a seated chin), one cluster with a two-seat sofa and its
                  armchairs at the sofa's ends, clear of it; cluster 1's
                  table a square card table with a teal baize
                  (UMBRA_CARD_TABLE); an inlaid rug (its field in the
                  cluster's velvet, cream band, gold lines and lozenge)
                  under each cluster with a chandelier, walnut boards
                  between. Each cluster is one velvet, teal or royal blue
                  (5c3-27): cluster 1 teal, each later one the other
                  velvet from its nearest earlier cluster's, so clusters
                  1, 3, 6 and 8 are teal and 2, 4, 5, 7 and 9 royal blue
                  (only 4 and 7, in the 3-4-7 triangle, share a colour);
                  the piano rug, banquettes with their chairs, booths and
                  stools stay teal. Two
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
                  a mantel (UMBRA_FIREPLACE), a hidden warm spot over each
                  shelf bay under the bulkhead grazing down the shelves
                  (BookcaseSpot, 5c3-28); the lit glass humidor on the
                  partition by the back-bar (UMBRA_HUMIDOR); a gramophone
                  (UMBRA_GRAMOPHONE); salon art (UMBRA_ART); four wicker
                  ceiling fans (UMBRA_FANS).

7. MATERIALS AND COLOUR (built-in materials only)
-------------------------------------------------
Main floor        Warm stone and oak: pale Limestone / Sandstone, pale Marble
                  or Granite floors, Wood for oak, black Slate / Basalt
                  accents. Walnut chair frames and stations; seats in a
                  warm oatmeal linen (OatmealLinen, item 7) piped in cognac
                  leather. The portal keeps the cabanas' cream.
Lower floor       HWA: the same family one value darker: black tile
                  (Slate), charcoal concrete, walnut-toned Wood. ECLIPSE:
                  black throughout, a polished black pit, black leather,
                  brass trim, a dark bronze halo, white LED and a violet or
                  deep blue wash (light, not paint).
                  HWA's upholstery is charcoal wool (CharcoalWool), the
                  reading nook's armchairs cognac leather (CognacLeather).
                  UMBRA: dark lacquer, teal velvet and gold (the user's
                  choice, DECISIONS U4), walnut boards; half its lounge
                  clusters in a dark royal blue velvet (5c3-27).
Structure         Raw board-formed Concrete (columns, stair, deck edges).
Kitchen           Stainless (Metal).
Accent            Brass / copper only (Metal or Foil, warm). Used as thin
                  lines, rings, trims, the wordmark. UMBRA uses its own Gold
                  for all its gold detailing; Brass everywhere else.
Colour            No painted accent colours. Colour comes only from fire,
                  food and plants. The exceptions are UMBRA's teal and royal
                  blue velvet seating (U4, 5c3-27) and HWA lower's small, dim exit signs
                  (ExitGreen, DECISIONS 5c2-2).
                  Celadon (the user, item 23.4) is a further exception, on
                  the celadon vases and small ceramics only.
                  LaserRed, ECLIPSE's rave red, is also UNBROKEN's signal
                  red, and only that, outside ECLIPSE (the fans'
                  lightsticks, the LIGHTSTICK SODA stirrer and the members'
                  accents; the user, brief 23 answer 9), through
                  Kit.Celeb.SignalRed. The photocards' art keeps its own
                  colours (Kit.Celeb.CardStyles; brief 23 answer 10).
                  SealRed (the user, brief 21 item 18) is another, on the
                  calligraphy scrolls' seals only.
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
  Embers             Neon           200, 72, 28  under a dark grate only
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
  LED white          Neon           222,228,236  ECLIPSE and the stadium
                                                only: ECLIPSE's LED lines,
                                                glow lines, corona, panels,
                                                lenses; the stadium's rig and
                                                DJ console screens (brief 42
                                                answer 63 and its settlement)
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
  Smoked bronze      Glass           92, 66, 42  Reflectance 0.15,
                                                Transparency 0.5: the glass
                                                bar's walls and door (the
                                                user, brief 21 item 11)
  UV violet          Neon           118, 64,232  ECLIPSE only: the door leak,
                                                the wash's violet lenses
  Blue LED           Neon            28, 58,224  ECLIPSE only: the wash's
                                                blue lenses, the laser lenses
                                                as built
  Club leather       Leather         26, 24, 24  ECLIPSE seating only
  Charcoal wool      Fabric          62, 60, 58  HWA lower upholstery
  Cognac leather     Leather         92, 58, 38  the reading nook's armchairs
  Exit green         Neon            40,160, 90  exit signs only, small and dim
  Oatmeal linen      Fabric         196,182,156  main-floor upholstery
  Celadon            SmoothPlastic  150,178,158  Reflectance 0.15: celadon
                                                vases and small ceramics
  Seal red           SmoothPlastic  178, 40, 30  the calligraphy scrolls'
                                                seals (낙관) only
  Tower white        Neon           236,244,255  the Seoul towers' megaframe
                                                edges, the stadium rig's
                                                strips and the stadium
                                                wall's white lines only
                                                (its forks, base, band,
                                                louvres, ring beam, arch,
                                                inner piers and the
                                                towers' base rings), the
                                                tower and wall lines run
                                                with the stadium's show;
                                                outside the frozen
                                                Kit.Palette, in
                                                Kit.SeoulTowers.Finish (the
                                                user, brief 42 answers 54
                                                and 63, brief 56 answer 10;
                                                the director, brief 56
                                                item 62)
Kit.Finish names the entry each piece uses: grill rims Brass; lift lobby
LiftHallStone (BlackStone) wainscot under LiftHallWalnut slats on the walls and
the ceiling, graphite lift doors, a LiftHallFloor floor (the Stone colour in
Marble, no Reflectance: a polished pale stone that shows the spots' pools;
brief 13 item 24), the end wall's hanji (Hanji) in a walnut frame with the
moon jar (Build/Moon's Kit.Moon tones), LiftHallBacking (PanelBack) behind the
slats on the core's concrete face, LiftHallGlow (Glow) in the ceiling slots (brief 15 item 27); the
lift cars' floors LobbyFloor (BlackStone); lower HWA board-formed Charcoal walls,
Charcoal ceiling, BlackStone 16 x 16 tiles; UMBRA Lacquer walls and ceiling
(UmbraCeiling), Walnut boards; ECLIPSE Black throughout (the pit PolishedBlack);
private rooms Walnut; kitchen wall, counter wall and back upstand Stainless;
light shaft cream Fabric (the palette colour without its transparency, inside
the Glass skin); Upholstery (the portal's lounger and lawn cushions, lamp
shades, Fitout.sofa's default; the main floor's seats are MainSeat, below) the
same cream Fabric, opaque.
Lower floor (phase 4): UmbraWall Lacquer; PitFloor PolishedBlack;
ClubFurniture Black (DJ, service bar, VIP booths, coat check, podium);
HwaCove Charcoal; LowerSeat Walnut (lower HWA chairs, stools, seat blocks);
ScreenFrame Walnut and Screen the cabana Fabric (private-room screens);
Bookcase Walnut and BookcaseInside Lacquer (the bookcase doors' outside and
UMBRA faces);
UmbraSeat TealVelvet, UmbraSeatRoyal RoyalVelvet (Fabric, rgb 30, 44, 112: the
royal-blue lounge clusters' seats and rug fields, 5c3-27), UmbraFrame Lacquer, UmbraGold Gold; TintedGlass
EclipseGlass; BarGlass SmokedBronze (Glass, rgb 92, 66, 42, transparency 0.5,
reflectance 0.15: the glass bar's walls and door, brief 21 item 11); BarPortal
Brass, BarPortalLed Glow, BarPlaque Hood (the door's portal frame and plaque);
ScrollMount CharcoalWool and InkPaper the cream Fabric, opaque (brief 21's
scrolls and art screen); BarSoju and BarBrown the soju and brown glass without their
transparency (the glass bar's bottles) and BarIce the Crystal colour, opaque
(its ice); Books, the book-spine tones in turn.
ECLIPSE (phase 5c1): ClubDoor Black; ClubRigging and ClubFixture Hood (plates,
heads, strobes, pars, cabinets, lasers, haze machines, DJ gear); ClubMetal Grate
(grilles, fins, plates); ClubCable Stainless; ClubCone Black; ClubLens and
ClubLine LedWhite; ClubUv UvViolet (the door leak; head and par lenses in
violet); ClubBlue BlueLed (the laser lenses as built, lit with their beams; head
and par lenses in blue);
ClubPlaque Black; ClubHalo Fin (the halo's dark bronze); ClubSeat ClubLeather;
ClubPiping Hood; ClubTrim Brass; ClubTop PolishedBlack; ClubSteel Stainless;
ClubIce Crystal; ClubAcoustic Hood; ClubMirror Water (a smoked mirror);
ClubLoungeFloor PolishedBlack; ClubThrow the cream Fabric, opaque; ClubBottles
(soju, brown and crystal glass) and Coats, in turn. The rave's red (brief 18
item 35, the user's yes to the frozen Palette): LaserRed (Neon, rgb 255, 26,
52), no Finish entry; the rave lights its accent in it (Kit.LightColorRed, the
"ECLIPSE rave" section).
HWA lower and UMBRA (phase 5c2): HwaSeat CharcoalWool; HwaPiping Hood; HwaTrim
Brass; HwaJoinery Oak; HwaTop BlackStone; HwaThrow and UmbraThrow the cream
Fabric, opaque; HwaMirror and UmbraMirror Water; SaltBrick Pork; UmbraPiping
Gold; NookLeather CognacLeather; ExitSign ExitGreen; UmbraWicker the Oak
colour in Fabric (the fans' blades); Onggi the Walnut colour in the Ceramic's
SmoothPlastic (a dark brown glaze); Banchan, Sauces and Stew the food tones.
Main floor and portal (phase 5c3; each names an existing entry unless said):
MainSeat OatmealLinen (main-floor chairs, stools, booths, banquettes, cushions,
the lounge's and waiting lounge's sofas); Vase Celadon (the hall's vases, the
2-tops' bud vases, the lobby console's vase); Moon the light shaft's cream core
(no part takes it: the moon is in MoonPlan's TONES, in Neon).
Dining: DiningFrame Walnut, DiningPiping CognacLeather, DiningTrim Brass,
DiningJoinery Oak (the tenon ends), DiningWear the OatmealLinen's Fabric in the
Concrete colour (a composition, as ShaftCore: the A6 sit-zones a shade darker),
DiningTop BlackStone, DiningSteel Stainless, DiningShadow Hood, DiningBench
Oak (built-ins, the platform), DiningWood Walnut (stations, ledges, sobans),
DiningPanel the opaque cream (byeongpung). Hall: HallMirror Water,
CoffeeBumper CognacLeather, Hanji the cream Screen fabric, LanternPaper the
opaque cream, Seokdeung Concrete, RugLine CharcoalWool, LivingWall and
WineBottles in turn. Portal: TerraceThrow CharcoalWool (the blankets: cream
would vanish on the oatmeal), LawnSeat the opaque cream with LawnPiping
MainSeat, LawnTop Oak, CabanaFanFrame Oak, Ripple Water (made nearly clear),
Herbs in turn. The drinks cart (6b2): CartBody Hood (the body, fridge cases and
frame), CartTrim Brass, CartTop BlackStone, CartCanopy OatmealLinen (opaque),
CartSeat CharcoalWool, CartBroth the Oak colour in the Ceramic's SmoothPlastic
(as Onggi composes); its bottles BarSoju and Ceramic. Restrooms and lobbies: RestroomBlock, Stall and Vanity
BlackStone, RestroomLining and Basin Stone, RestroomDoor Walnut,
RestroomMirror Water, Wc Ceramic, LobbyBench and LobbyConsole Walnut,
SignPlate Brass with SignText BlackStone, ExitText Ceramic. Stair: CapRail
Brass, Nosing Glow, PendantGlobe the shaft's cream core. Architecture:
PanelSlat Walnut on PanelBack Hood, Skirting BlackStone, Crown Oak, Sill
BlackStone, ShadePocket Fin, Blind OatmealLinen, Mat CharcoalWool.
Build code reads all of these from ServerStorage.DalbitBuild.Kit
(Kit.Palette, Kit.Finish); the Palette's values live in one module,
ReplicatedStorage.DalbitShared.KitPalette, which Kit re-exports as
Kit.Palette (the server's Kit reaches it through the forwarder
ServerStorage.DalbitBuild.KitPalette).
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
drink-ledge rings round its columns. The third recorded exception is the
hall's moon (the user, items 23.3, 33 and 35): a round form in a 16-square bay
on the core's south face, from 24 to 40 above the main floor, a glowing moon jar
(Build/Moon, section 5) in a slim stainless bezel, whose two halves make its
outline gently lopsided, as a hand-thrown jar's; the brand is moonlight, and a round form over the entrance is the one
place on the main floor a curve earns. The stair's
landing pendant echoes it in opal globes (balls). The rest of the building
stays square.


9. LIGHT
--------
Time of day       The saved place holds golden hour, the frozen Lighting
                  below. In Play the hour moves on each client from one
                  shared server clock (Sky cycle, below), the same for
                  every player.
Rule             All architectural light is hidden: coves, wall washers,
                  glowing panels, the light shaft. The only visible fixtures
                  are the grill hoods / pendants and a few small brass lamps;
                  in HWA lower also the floor lamp and the picture light by
                  the UMBRA door (its downlights are recessed, hidden); on
                  the main floor also the stair's opal-globe pendant and
                  the hanji lantern wordmark (light inside paper); on the
                  terrace only, its string lights and patio heaters
                  (below); in UMBRA only, its chandeliers, sconces, fringed
                  lamps and fireplace (U2);
                  in ECLIPSE only, its light rig and table pucks; in the
                  lift halls (Kit.LiftHall), the small Glow downlight disc
                  round each spot, so a guest sees where each pool comes
                  from, the glowing ceiling slots, the backlit hanji panel
                  and its moon (Build/Moon's jar, Neon at Kit.Moon.LiftHall's
                  Scale). One warm
                  colour temperature everywhere except inside ECLIPSE
                  (below) and the Sky Garden's ceiling art (section 27).
Mood by zone      Main floor bright and open; lower floor dark and intimate;
                  club and speakeasy dimmest.
Light colour      255,196,140 (about 2800 K) for every light; a seated hood
                  warms to 255,176,112. The one exception is fire: grill
                  ember PointLights and UMBRA's fireplace are 255,156,84,
                  and so are the fires of the patio heaters, the seokdeung
                  and the cabana lanterns.
Terrace           The one place outdoors with exposed light (the user, item
                  23.5, against rec): a string of lights over each terrace
                  grill's row, six in all, from glass line to glass line,
                  its lowest point STRING_CLEAR over a door's height and a
                  cabana's top; its bulbs are low Glow with no lights of
                  their own but one real light over the grill (StringLight).
                  Each patio heater glows as Embers behind a grille under a
                  reflector cap, with one fire-coloured light (PatioHeater)
                  that flickers (section 13). Both cast no shadows. The
                  drinks cart's canopy hides one warm light under its
                  ridge (CartCanopy, a PointLight on a hidden carrier, no
                  shadows) and each of its fridges a CaseGlow.
ECLIPSE           The one zone exception, inside the club only (B3, F14;
                  DECISIONS "ECLIPSE detail" 6, 10b, 14, 15, 17): a colour
                  wash driven by the music, one saturated colour at a time,
                  violet (Kit.LightColorUv) or deep blue
                  (Kit.LightColorBlue), changing every 16 bars at most (a
                  crossfade) and cutting on each drop (the quiet scenes' wash
                  is true blue); and fixed white
                  (Kit.LightColorLed) for the halo, the corona and the
                  table pucks, a constant moon over a changing room. The
                  haze glows in the wash's colour (self-lit, no light
                  instances), breathing with the set's swell (the raw
                  level smoothed twice over HALO_SWELL_TAU, mapped over
                  HALO_LEVEL_LO..HI, the swell's own p5..p95), lifted by
                  HAZE_WASH_BURST on a burst, at ClubLife's RaveHaze_Base of
                  its build rate under a room-wide field (the silhouette
                  haze, "ECLIPSE rave"); the mist is a steady faint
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
                  FLASH_CAP_RATE a second, the user's cap. The laser
                  engine draws ECLIPSE's twelve lasers (section 33.3,
                  ECLIPSE lasers): four hung under a slim black bar
                  between the DJ stacks' tops, a pair on stand-off
                  brackets on the west wall and over the south
                  partition's two doors, a pair on short pendants from the
                  ceiling by the north glass, and the two on the stacks.
                  Only while Kit's Booth or Walls set is off does the
                  build put just the two stack lasers in, fanning 7 blue
                  Beam lines each: dark between bursts, full through a
                  burst, fading over LASER_FADE; every beam tilts upward,
                  stays at or above LASER_MIN_Z (a head standing on a
                  counter on the VIP ledge, plus LASER_HEAD_CLEAR) along
                  its whole length and ends where it hits (the user's
                  rule, DECISIONS "ECLIPSE detail" 10b). The halo's glow lines and the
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
                  pucks), UMBRA's chandelier cores, the terrace's
                  string-light bulbs and heater Embers (above), the Sky
                  Garden's ceiling art, its paper, pale inks and colours
                  Neon at night only (section 27), and the moons
                  (Build/Moon, section 5: the hall's, G's and the lift
                  halls'), Neon at a calibrated scale of their tones
                  (Kit.Moon), a steady soft glow, and the Seoul towers'
                  megaframe edges, the stadium rig's strips and the
                  stadium wall's white lines (its forks, base, band,
                  louvres, ring beam, arch, inner piers and the towers'
                  base rings) in Tower white, the tower and wall lines
                  running with the stadium's show (section 7).
                  The stair's
                  Glow nosings, under each tread's nosing, are lit parts
                  without lights.
Fixtures          Every light is built by Kit.light from its fixture type's
                  Kit.Light entry (class, brightness, range, angle, face,
                  shadows): grill hoods (HoodLight SpotLight 3 / 16 / 60 deg)
                  and embers (EmberLight PointLight 1.2 / 8, fire colour) on
                  every grill table; oak-raft downlights (0.3 / 25); the
                  portal soffit lines; the lift halls (Kit.LiftHall, all
                  shadowed: the fill LiftHallFill SurfaceLight on each of
                  the four glowing ceiling slots, 0.03 / 24, the darkest
                  floor value 0.12 shared among them; the end wall's
                  hanji panel's Panel light and its moon's Moon light; a LiftDoorSpot
                  SpotLight at a grill hood's 3 on each lift door, its
                  cone from the leaves at a standing guest's height to
                  the floor a door's width out; LiftSignSpot,
                  LiftDirectorySpot (the lobby directory's, brief 19
                  item 15), LiftVaseSpot and LiftPlanterSpot at the same; each spot's Angle and
                  Range follow from the hall's geometry, its target at
                  half its Range, REACH, in the beam's core; each spot in
                  a LiftDownlight disc, Glow, DOWNLIGHT across; the main
                  lobby's vitrine's LiftVitrineGlow, 3 / its diffuser's
                  height over the floor over REACH, no shadows, on the
                  diffuser under its cap); the light
                  shaft; the kitchen trough hood and butcher case; the
                  wordmark washers; table lamps (main lounge, bar lounge,
                  UMBRA); the HWA coves; the back-bars; the communal trench;
                  HWA lower's hidden downlights (HwaDown SurfaceLight 1 / 20
                  / 60 deg over the seating, shadowed; HwaWalkDown 0.5, no
                  shadows, over the walkways), its lit cases and the
                  picture light (PictureLight); UMBRA's chandeliers,
                  sconces, banquette panels, humidor and fireplace
                  (Fireplace PointLight 1.2 / 10, fire colour, shadowed),
                  and its hidden spots under the bulkhead, one per library
                  shelf bay (BookcaseSpot SpotLight 0.5 / 20 / 90 deg, no
                  shadows, 5c3-28), and one DOOR_H out from each bookcase
                  door aimed at its shut face (DoorFaceSpot SpotLight
                  1 / 20 / 45 deg, no shadows, 5c3-30);
                  ECLIPSE's rig, pars, corona, pucks, rail strips and LED
                  edges; on the main floor and portal (phase 5c3) the
                  restrooms' downlights and backlit mirrors (RestroomDown,
                  Panel), the hanji field's
                  glow sheets (Panel), the moon (Moon, the shaft's values),
                  the hanji lantern (Lantern), the living wall's washer
                  (LivingWash), the meat fridge and the wine wall
                  (CaseGlow), the seokdeung (Seokdeung, half an ember
                  light), the stair pendant (StairGlobe, two), the pass's
                  heat lamps (HeatLamp), the terrace's strings and heaters
                  (StringLight, PatioHeater), the cabana lanterns
                  (CabanaLantern) and the drinks cart's canopy light
                  (CartCanopy, 6b2); and in each furnished HWA private room
                  one hidden RoomDown (item 25: half a HwaDown's
                  brightness, a 90 deg cone, a dim warm fill under the
                  hoods). Every light phase 5c3 adds casts no shadow; the
                  hood and ember lights of the main floor's 45 grill places
                  keep their shared Kit.Light entries, shadowed (item 4: a
                  table's lights keep their values). 415 lights, 252 of
                  them casting shadows (the offline build's count, section
                  18); small accent lights (a few
                  studs of range, or behind fabric) cast none. A part with
                  a light inside it casts no shadow (lamp shades,
                  chandelier cores, the opal globes), or it would box the
                  light in.
Lighting          FROZEN since kit lock: changing any value below needs the
(Lighting         user's approval. LightingStyle Realistic (local lights
service)          cast shadows), PrioritizeLightingQuality on. ClockTime 17.65 with
                  GeographicLatitude 37.5 (Seoul): sun ~5 deg up, 14 deg south of west, grazing
                  the south facade. In Roblox the dusk sun swings toward +Z
                  (plan south) as latitude rises above ~23.4, so latitude is
                  the knob for sun azimuth. Brightness 2.2, Exposure -0.3,
                  Ambient 37,34,32, OutdoorAmbient 120,106,98,
                  ColorShift_Top 255,206,160, ColorShift_Bottom 0,0,0,
                  EnvironmentDiffuseScale 1, EnvironmentSpecularScale 0.6,
                  GlobalShadows on, ShadowSoftness 0.2.
                  Atmosphere: Density 0.35, Offset 0.2, Color 200,210,222,
                  Decay 232,200,168, Glare 0.6, Haze 1.0 (clear air,
                  no smog; DECISIONS gd-1). Sky: default
                  skybox (its moon kept), StarCount 0, SunAngularSize 21.
                  Bloom: Intensity 0.5, Size 24, Threshold 1.8. SunRays:
                  Intensity 0.05, Spread 0.5. ColorCorrection: Saturation
                  -0.1, Contrast 0.05, Tint 255,248,240. No DepthOfField.
Sky cycle         At runtime only, nothing saved (phase 5d, Kit.Atmosphere;
(phase 5d)        DECISIONS 5d-5 to 5d-8, 5d-13 to 5d-16, 5d-18 and 5d-21
                  to 5d-29). ServerScriptService.DalbitSky's
                  Sky keeps the one clock and publishes Kit.Atmosphere and
                  the sky's context values on ReplicatedStorage.SkySync;
                  on each client SkyCycle (ReplicatedStorage.DalbitSky)
                  moves Lighting and its children from them, so nothing
                  replicates and the saved place keeps the frozen values
                  above.
                  The day: a full 24 hours in one 20-minute loop with no
                  skip (Kit.Atmosphere.Segments), starting at Golden:
                  about 9 minutes of day, 2.5 of sunset, 7 of night and
                  1.5 of sunrise. Keys (Kit.Atmosphere.Keys): Golden
                  (the frozen values), Sunset, Blue, Night, NightEnd,
                  Dawn, Sunrise and Noon; the dawn keys mirror the dusk
                  ones about noon (Kit.Atmosphere.Sun). ClockTime runs
                  forward through midnight. The engine switches the
                  moon's light on and off at once, so the light is held
                  at 0 across the moonrise and moonset brackets
                  (Kit.Atmosphere.Moonrise, the moonset its mirror) and
                  eased back either side.
                  Held at every hour (Ambient outside the interior
                  zones): Ambient, Bloom, ColorCorrection's
                  tuning, ShadowSoftness, EnvironmentSpecularScale,
                  LightingStyle and GeographicLatitude. The lower floor
                  keeps its tuned exposure at every hour (no daylight
                  reaches its rooms, LS14); SkyCycle blends it into the
                  main floor's by the camera's height across the stair
                  and the lifts. Inside an interior zone the ambient is
                  darkened on top of the hour (Interiors, below). At
                  night a field of stars shows above
                  the haze, and the skyline's lit windows warm toward
                  Context.Finish.NightGlow (section 13).
Interiors         (brief 13 item 24, the user's yes to a local per-zone
                  Lighting change.) The frozen Ambient and OutdoorAmbient
                  light every surface evenly, even in a windowless room,
                  so on each client SkyCycle darkens them inside an
                  interior zone: hidden parts tagged DalbitInterior
                  (Kit.Atmosphere.Interiors, Kit.interior), each naming
                  its entry. With the camera inside a zone's box, both
                  ambients are multiplied by the entry's AmbientScale and
                  its Exposure is added to the exposure, on top of the
                  hour, the floor's exposure and the rain; where zones
                  overlap the darkest entry holds; every change eases
                  over EaseS (1 s). Entries: LiftHall (AmbientScale 0.25,
                  Exposure 0), on every lift hall (Core.floor's
                  LiftHallZone, floor to ceiling over the ceiling's
                  footprint) and every lift cab (LiftBuild's Cab, riding
                  with the car). The pure part (the box test, the pick,
                  the ease) is ReplicatedStorage.DalbitSky.Interior, with
                  its offline test studio/sky/tests/interior.luau.
Rain              Occasional showers at night (DECISIONS 5d-15, 5d-18;
                  Kit.Atmosphere.Rain), planned by the server and shared
                  by every player. On the main floor and outside the sky
                  greys and dims (Rain.Shift, Rain.Scale) under a
                  client-made Terrain.Clouds overcast (Rain.Overcast),
                  fading in and out with the rain; the lower floor and
                  the club are untouched. Below the cloud deck the
                  street's sky greys and dims with it (Outdoors, by the
                  camera's height; WeatherConfig.Street). Where the rain
                  falls (the sky mask), its streaks, splashes and drops
                  are in section 13, the rain's sounds in section 14.
Storm             (brief 34; ReplicatedStorage.DalbitSky.WeatherConfig and
                  StormPlan, pure; ServerScriptService.DalbitSky.SkyStorm.)
                  A share of the automatic showers are thunderstorms
                  (Storm.chance), picked from the shared clock's start and
                  the cycle's count (StormPlan.isStorm), so every player
                  gets the same storm; staff call one with the STORM rain
                  cue (section 15). SkySync's Storm is true once a storm
                  shower has started and stays while it fades out: the
                  rain's carriers emit Storm.rainScale times their rate
                  and the overcast thickens (Storm.cover). The server plans
                  the flashes from the same clock a few seconds ahead and,
                  at each, writes FlashStrength (the plan's strength times
                  the rain's level) and then FlashAt in one frame; none
                  while the level is under Storm.minLevel. On each client
                  SkyCycle flashes the sky from FlashAt (StormPlan.envelope:
                  a rise, a fall and a restrike; WeatherConfig.Flash's look
                  and exposure). REDUCE MOTION scales the flash by
                  Flash.calmScale. Inside Private Residence 1 the camera
                  receives no flash. Entering during a strike clears its
                  effect immediately and leaving reveals only the rest
                  of the pulse. The bolts are in section 13 and thunder
                  is in section 14.
Misty dawn        (brief 34; WeatherConfig.Mist, DawnMist, pure.) While it
                  rains in a dark night the server sets SkySync's MistNight
                  to the night count; while MistNight is the count shown
                  (DawnMist.armed), the dawn rises into fog round the tower,
                  full at sunrise and cleared by mid-morning (Mist's keys
                  and shares), on the main floor and outside. A cue that
                  moves the sky into or out of the dawn fades the fog at
                  the rain's pace (Rain.inS up, Rain.outS down;
                  DawnMist.toward).
Staff cues       The place's owner and the members of group 802018614
                  set the hour and the rain from the sky panel or by chat
                  command (section 15); the server checks every request.
                  A time cue (Kit.Atmosphere.Jumps) eases to that key
                  over 20 s and holds it; Cycle carries the automatic day
                  on from the time held, with no jump: the server re-bases
                  the shared clock's CycleStart (SkyClock.resume, keeping
                  the cycle's count, so the night's planned shower and
                  storm stay the ones planned). Releasing a staff event's
                  own hold rejoins the clock where it stands instead, as
                  the night count ran on it.
Event nights      Every third night the sky passes into (nights 3, 6,
                  9 ..., counted from the server's start, a hold stopping
                  the count; Kit.Atmosphere.EventNights) is an event night,
                  from dusk (the Blue key, ClockTime 18.45) to dawn (the
                  Dawn key, 5.55): Kit.Atmosphere.Night, the rain's night
                  too. See section 15 (DECISIONS 5q-en). Each event night
                  has a drone light show whose middle is the night's
                  middle (section 13).


10. GREENERY
------------
Lush in the wind portal (lawn, planters, trees, two pines and an herb box).
Indoors, one quiet gesture per space at most: in HWA lower, small planters at
the light shaft's base, the A1 pocket and the nook screen (HWA_PLANTERS) and
the nook's plant group; in UMBRA, two potted trees. The hall is the amendment,
under the user's own pick of planters "along the hall and between rafts" (item
8): between the rafts doesn't fit (every spot breaks a 6 aisle or the 12.00
lanes beside the void), so the hall has the two head planters at the channels'
heads (a small tree and ferns), the living wall over the coffee bar and the
three celadon vase plinths, with lotus in the water. Each lift lobby has
bamboo in a planter (two below).


11. HERO OBJECT: THE GRILL TABLE
--------------------------------
Main floor        12 x 6 dark stone top (Basalt / Slate), one central grill,
                  seats 6 (three per long side). Indoors a matte black
                  cylindrical hood with a brass ring hangs from the oak raft;
                  it is also the table's pendant light. Beside the 6-tops
                  (item 7): 2-tops (a 4 x 5 top, one grill under a smaller
                  hood, HOOD_R_SMALL), booth tables (a built-in bench along
                  each long side, its back BOOTH_BACK_H, over a seated
                  head), tables seated on their glass side by a banquette
                  (its back DINING_BANQUETTE_BACK_H, level with the table
                  tops, so the view stays open), and on the core-side
                  platform two 6-seat sobans, low tables at SOBAN_Z with
                  their grills and hoods, floor cushions round them. 45
                  main-floor grill places in all, each with the detailed
                  table and hood, the full setting and its number (L2).
Portal            Same table, long axis north-south, with a freestanding
                  horizontal vent along its axis instead of a hood.
Lower floor       Private-room and open-floor tables are 8 x 5 and seat 4.
                  The soban on west room 2's platform is a low table with a
                  grill, its top's underside SOBAN_Z above the platform,
                  with four floor cushions round it (A16). Each carries its
                  number (section 6, Table numbers).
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
Main floor (item 7): Korean modern chairs with slim walnut frames
(DiningFrame), tapered legs with stretchers, oatmeal linen seats and backs
(MainSeat) piped in cognac leather, oak tenon ends, brass sabots and darker
sit-zones (A6); armchairs at the 2-tops and a child booster on the first
chaired 6-top of each zone's list. The built-ins are oak: the booths' benches with backs over a seated head, the
glass banquettes (north, the wing's portal glass) with backs and a shelf level
with the table tops, oatmeal cushions, and the floor-seating platform with its
walnut sobans, oatmeal floor cushions and byeongpung. Window ledges: walnut
counters with brass foot rails and square counter stools with backs and
swivels. Four walnut service stations: a sideboard with drawers and doors
under a dark-stone top and a walnut gallery rail, a POS screen, plate and bowl
stacks, pitchers and cups. The waiting lounge's oatmeal sofa and armchairs
round an A7 table; dark-stone standing tables in the hall. Lower floor: in
HWA Korean modern chairs (walnut frames, slim tapered legs with stretchers, charcoal wool seats and backs with piping),
detailed grill tables and hoods, square stools with backs at the glass bar
and the communal counter, club lounge chairs round legged low tables, the
nook's cognac wing chairs and bench, the soban and floor cushions, and in
the rooms sideboards, byeongpung and coat racks; in UMBRA big velvet
club lounge chairs (4 x 4), each cluster teal or royal blue (5c3-27), and a sofa round small round A7 tables, the card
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
phases reuse. Lounge: low oatmeal-upholstered sofas on oak. Terrace: the main
floor's chairs and detailed tables, every other chair with a charcoal wool
throw (TerraceThrow). Portal cabanas: oak frames with cream fabric that sways
in the wind, dressed with floor cushions, a low table and a fan. Portal ends:
oak loungers with cream cushions piped in oatmeal, umbrellas between them,
long dark-stone benches, lean rails and telescopes. The terrace drinks cart
(6b2): two counter stools (Furniture.stool "counter") in charcoal wool on
black frames with brass sabots, no backs, at its counter's guest side.


13. MOTION
----------
Always slow and small: cabana fabric sways,
hoods and vents respond to seating, air taxis glide on fixed routes, and on
the lower floor fans turn, potted trees sway, the fire flickers and stone
pots steam, and on the main floor and portal the water ripples, grills smoke,
fires flicker, plants sway and fans turn (below). Through the evening the
city's lights wake floor by floor and warm at night, a deck of cloud drifts
below the junction, and in a shower rain falls wherever the sky is open and
drops run down the glass that faces it (phase 5d and brief 66, below), all on
each client.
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
                  snapshot stays stable. Each craft hums (section 14).
                  Section 20.
Ambient           The shared client motion script (DECISIONS 5c2-2):
                  Ambient, a Script with RunContext Client that
                  Build.motion clones once into the Building's root with
                  every Kit.Motion value as an attribute, read live (so
                  they can be tuned in Play). Constructors tag the moving
                  pieces with CollectionService tags (Kit.Motion's
                  FlickerTag, FanTag, SwayTag, SteamTag, SmokeTag,
                  RippleTag); the script follows them as they stream in and out and moves only
                  those within Range (120) of the camera, putting the rest
                  back at rest. UMBRA's wicker fans turn (FanSpeed, one
                  turn in 8 s) about their Pivot attribute; tree canopies
                  tagged by Fitout.tree's spec.sway (UMBRA's potted trees,
                  the HWA planters) lean SwayAngle 2 deg either way over
                  SwayPeriod 7 s; the fireplace's light and ember bed
                  flicker together down to FlickerMin of their rest value;
                  each grill's ember bed (a FlickerTag part named
                  Kit.Motion.EmberName, the grill tables' and the communal
                  trench's) takes Kit.Motion.EmberColor as its rest colour,
                  so an older build glows the same; while anyone sits at its
                  table (a Seat in the model carrying SeatedAttribute, SizzleAt;
                  an ember with no table, the trench's, counts as sat) its
                  colour drifts toward EmberDriftColor, its light dips up to
                  EmberLightDip and a client-made ParticleEmitter rises
                  EmberSparkRate sparks a second that die before the grate's
                  top, all easing in over EmberEase s with a random phase per
                  grill; unsat, or with the player's Setting_ReduceMotion on
                  (Kit.Motion.ReduceMotion), it holds a steady glow;
                  each stockpot's steam ParticleEmitter (the
                  engine's smoke texture, SteamTexture, item 25) runs with
                  the Steam values. A piece's plan position sets its
                  phase. The server's pieces stay at
                  rest, so nothing replicates and the snapshot stays
                  stable. ClubRig stays separate.
Main floor        Ambient also moves the main floor's and the portal's
                  tagged pieces (phase 5c3), slow and small, on each client
                  only: Ripple (K2), each
                  channel's near-clear ripple sheet bobbing RippleAmplitude
                  and tilting RippleTilt about its long axis over
                  RipplePeriod; Smoke, a faint smoke ParticleEmitter (the
                  default texture) rising off every main-floor grill's
                  embers into its hood (Furniture.grill's motion option;
                  the terrace grills, under their downdraft vents, have
                  none); flicker on those grills' embers and ember lights,
                  the terrace grills' too, the communal ember trench's
                  bed and TrenchEmber light, the patio heaters, the cabana
                  lanterns and the seokdeung; sway on the hall's planter
                  trees and ferns, every third clump of the living wall,
                  the portal's trough trees and pines and the herb box's
                  clumps; the kitchen's stockpots steaming; and the three
                  cabana fans turning.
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
                  the level. Drops and peak bursts come from a loudness
                  detector, except on a track with a cue map (published
                  as ReplicatedStorage.ClubLife's CueMap_<key>: the
                  track's hand map in Kit.ClubLife.Cues, else the cues of
                  its analysis in Show/TrackData, through Show/TrackCues
                  and ClubCues.encode; CueMaps, warned once at start when
                  a track has neither): there ClubCues (ReplicatedStorage.
                  DalbitClub) fires drop, break and burst looks at the
                  track's own times from the player's Track and
                  TimePosition: the lasers' rise starts CueLead early, a
                  drop's flashes and wash cut land on the time
                  (docs/detail-notes/eclipse-cues/README.md). There the
                  detector fires no drops, and no peaks within
                  CuePeakWindow of a burst entry (elsewhere its peaks still
                  run). The maps
                  hold b4's high-confidence times from
                  docs/detail-notes/eclipse-cues/cues.md, builds left out.
                  Each map flags its biggest drop, or two all but level
                  (1 to Kit.ClubLife.CuePeaks), as a peak ("96.05 drop
                  peak": the highest post-drop level in the track's
                  loudness log, by the cues.md method), sent as peak on
                  the club's cue signal.
                  The VIP dance inlay's tiles (the VipDance model, through
                  the script's ObjectValue VipDance) flash to
                  VipDanceFlash on each drop's and burst's start (cued or
                  detected), falling away over VipDanceDecay, and between
                  flashes breathe at VipDanceBase with the swell and the
                  bass beat; dark under Off, steady under Hold. While the
                  local player's Setting_ReduceMotion attribute is true
                  they glow steady at VipDanceStill instead. The values
                  are Kit.ClubLife.Client's (ReplicatedStorage.ClubLife).
                  The haze puffs drift and turn slowly; the mist drifts the
                  same way, steady. The clock runs on
                  frame time and drifts toward
                  workspace:GetServerTimeNow(), so every player sees about
                  the same show. The rig's Cue attribute (Music, Scan,
                  Strobe, Hold, Off) is the hook for DJ and staff control;
                  the staff's LIGHTS cues set it on each client (ECLIPSE
                  LIGHTS). Parts are anchored and move by CFrame from the
                  rest pose the server keeps, so nothing replicates and the
                  snapshot stays stable.
ECLIPSE rave      The rig's show has four levels (brief 18 items 21, 29, 30
                  and 35; Kit.ClubLife.Rave, published on
                  ReplicatedStorage.ClubLife as Rave_* and RaveHalo_*).
                  Normal, under a staff cue other than Music or with the
                  player's reduce motion on (and with no hook or values), is
                  ClubRig's show above, unchanged. Club, a club track on a
                  normal night, hands the overhead loop (the halo's two glow
                  lines and the corona) to RaveRig
                  (ReplicatedStorage.DalbitClub, RunContext Client) for
                  HaloShow's calm show. RaveRig is the venue runner: one
                  RigSession per show rig (the rig model's CollectionService
                  tag ShowRig, and until the build turn the untagged ECLIPSE
                  rig), the rig's ShowVenue attribute (unset: eclipse) naming
                  its Kit.ShowVenues entry; each session writes only its
                  venue's bus (RaveBuses), which a rig's ClubRig reads
                  (ClubRigBus). RigSession owns the frame's order, the room
                  writers (RoomBus), the family check (RigFamilies: a family
                  nothing lights warns once at the start) and the venue's
                  VenueShows entry, over two drives: RigClub for a rig with a
                  ClubRig script, RigStadium for a rig with none. Each session
                  runs its venue's show session
                  (VenueShow, made by RaveRigVenue: immutable numerical scene
                  data is generated offline in PreparedNumerics; each requested
                  track lazily binds it and builds its cues, transitions and
                  room, then steps once a frame). Its VenueShows entry supplies
                  ClubBlastsWire's event source while it runs. A venue
                  with no Rave values (a dormant one) runs no session and
                  warns once; everything else stays ClubRig's, with
                  no beat flashes. Before publishing, run
                  sh studio/club/tests/prepared_freshness.sh; regeneration
                  and input coverage are documented in
                  docs/detail-notes/45-precomputed-shows/README.md.
                  The pattern slot (brief 85, Kit.ShowCoord.Pattern.Enabled;
                  docs/detail-notes/85-coordinated-firing/) is resolved once
                  a frame in the session's step, after the input and before
                  the rest or the frame (RigSession's drive.resolve,
                  CoordVenue.resolve), so every family reads that one frame;
                  with reduce motion the rest path still takes its lamps,
                  heads and the rig's marks. The session and ClubRig are
                  render steps (Kit.ClientGate.Render: the session's
                  SessionStep first, ClubRig's RigStep and InlayStep after
                  it), so ClubRig renders the bus written that frame. Each
                  laser draws the look whose figure holds it (membership:
                  LaserFrame, LaserDraw.inFigure). While the slot holds the
                  heads (the bus's slotHeads) they take its poses as planned,
                  with no drop or headDown flash of ClubRig's. With
                  Kit.ShowCoord.Landing.Enabled the landing light
                  (LandingRig) lands 16 spots, the 12 heads' (the eight halo
                  heads and the four floods) and the four pars', each a real
                  shadowed SpotLight; a par's own light is off while a
                  landing light owns its spot (ClubRigPars.land and landed).
                  Rave, a hard track
                  (Kit.Sound.Party.Eclipse) on a normal night, and Event, the
                  staff's event mode (SkySync's Event), hand it the lasers too
                  and add beat flashes for the heads and strobes. Ownership:
                  RaveRig sets the rig attribute RaveOwn on its own client to
                  a scope, Loop at Club or All at Rave and Event; ClubRig's
                  rave hook then leaves the loop (and with All the lasers)
                  alone and answers the scope on RaveYield, and only then does
                  RaveRig write them, so the two never write one property in
                  the same frame; a scope it stops asking for it hands back in
                  that frame (the loop's built colours exactly, the beams'
                  built widths). Under All, while RaveRig sets RaveFlash
                  (FlashOn seconds on each flash beat) ClubRig flashes the
                  heads and strobes as on a drop, within FLASH_CAP_RATE a
                  second (the user's cap, at every level; a beat flash the cap
                  holds back is left out); RaveFlash carries the level's
                  FlashBoost, so those beat flashes, not a drop's own, light
                  the heads and strobes that many times as bright (Rave 1.15,
                  Event 1.3). A ClubRig without the hook never answers: at
                  Rave and Event, after Rave_HookWait RaveRig writes the
                  lasers and loop over it instead, deferred from its own
                  RenderStepped handler, and the beat flashes are missing; at
                  Club ClubRig's show stays. The clock: a track with a
                  published tempo (Tempo_<key>) runs on a beat grid anchored
                  on its cue map's first drop (the track's start with no
                  drop); any other on ClubRig's Beat onsets, re-anchored on
                  each drop. A phrase is 32 beats. A beat faster than
                  FLASH_CALM_RATE is counted half time. The sections come from
                  the cue map (ClubCues; a drop flagged peak runs at Event's
                  values), else from ClubRig's detector (its Drop and Burst):
                  drop (from a drop to the next break; a burst inside one
                  starts it again, one in a break is left out), break, build
                  (from a build cue, else Rave_RampBeats before a mapped drop,
                  its progress reaching 1 on the drop's time) and main. The
                  lasers (the user, brief 18 items 31 and 32: each beam on its
                  own control, in order): each unit's seven beams move in
                  groups of 2 to 4 (Rave_GroupMin, GroupMax), each group a
                  rigid fan (its beams Rave_GroupSpacing apart) with its own
                  phase, sweep period and direction; the second unit mirrors
                  the first. One look runs at a time (Rave_LooksAtOnce; the
                  cones run the room's other, brief 18 item 41), from the
                  level's Looks list, each held LookBars bars (Rave 16, Event
                  8): cross (wide
                  swings, the units' beams crossing), fan (opening out and
                  closing), alternate (the groups a beat each in turn), scan
                  (some groups swinging, the rest still), stabs (on each beat
                  about Density of the groups together) and chase (one group
                  at a time, now and then). For DropFanBeats after a drop
                  every group stabs on each beat. Every start, stop and stab
                  falls on a beat and every turn on a beat or half-beat. At
                  most Cap of a unit's beams are lit at once (Rave about half,
                  Event three quarters), all of them only through the first
                  beat of a peak drop (Rave_PeakAllBeats). Between drops the
                  fan is dark at Rave; at Event LowShare of the groups stab
                  every bar. A build's stabs grow denser and brighter and its
                  sweeps faster into the drop. Lit beams are bolder
                  (LaserWidth), stronger (LaserT, LaserBrightness) and sweep
                  wider (SweepScale), the tilt still between LASER_RISE and
                  LASER_TILT, never down, each beam ending where its ray hits.
                  The loop (HaloShow), each level its own look from its own
                  patterns (Halo.Levels.<level>.Patterns), changing each
                  phrase and turning direction each phrase: Club smooth, white
                  only, half time and never dark; Rave sharp, white with
                  violet accents, on the beat, with a pump on each beat of a
                  drop, a full-loop flash on each drop (stronger on a peak),
                  black on a break then a dim ember, and a build that speeds
                  the chase and fills to full on the drop; Event spirals,
                  rings and strobes, violet-led with white flashes, double
                  time, with every drop moment. The room's colours (brief 18
                  item 35): white is structure (the beams, the halo's body,
                  flashes); one accent at a time is the rest, violet
                  (atmosphere, Kit.LightColorUv and Palette UvViolet) or red
                  (energy, Kit.LightColorRed and Palette LaserRed, rgb 255,
                  26, 52), never both at once anywhere in the room. ClubRave
                  decides it (the state's accent and allRed), changing it only
                  on a phrase change or a drop: Club alternates
                  Rave_ClubAccents (violet, red) a phrase each; Rave is red;
                  Event is violet, red from each drop to the first phrase
                  change at least Rave_DropMinBeats (16, half a phrase)
                  after it (the beat grid anchors on a track's first drop,
                  so a later drop can land just before a phrase change;
                  brief 19 item 17); a peak drop at Rave or Event turns the whole room
                  red for Rave_PeakRedBeats. RaveRig hands it to ClubRig's
                  wash (the heads' wash and lenses, their beams, the haze, the
                  pars) through the rig attributes RaveAccent and
                  RaveAccentLens, which take the place of the wash's violet
                  and blue; the silhouette haze (brief 18 item 50, DECISIONS
                  rave-9 and rave-10; Kit.ClubLife.Rave.Haze, ClubLife's
                  RaveHaze_ attributes, read each frame so they tune
                  live): ClubRig's hook runs the pit's own haze at Base of
                  its build rate and adds a field of client-local emitters
                  over the whole club less the vestibule
                  (ClubRave.hazeField: columns Cell across, floor to
                  ceiling, full over the pit and thinning as
                  exp(-d / Spread) with distance from it), Density times
                  the pit's build rate in all, at every level; the field's
                  puffs ParticleSize across at Opacity; every haze puff at
                  Glow of the wash haze's brightness with LightEmission
                  Emission, so it glows in the colour, never white; with
                  an accent the haze takes it toned Tone from white and
                  AccentShare of the field drifts in Patches patches at
                  the full accent (PatchSize across, PatchDrift times
                  Billow studs a second on the shared clock), white and
                  one accent only; the white mist runs at MistShare of its
                  build rate with the same Glow and Emission, in the
                  haze's colour while there is an accent (its own white
                  at Normal); on each drop's start (not at Normal)
                  RaveRig puffs Burst puffs from each haze machine's nozzle
                  (PeakBurst times as many on a peak drop); colours its own lasers (at Rave and Event each
                  group white or the accent, about a third of the lit beams
                  accent (Rave_AccentLit, from Kit.ClubLife.Rave.Mix: 60%
                  white, 30% accent, 10% dark), the units always alike; at
                  Club the whole fan in the accent toned to Rave_ClubLaserTone
                  of it, ClubRig's motion unchanged); each laser's lens
                  follows its beams (rave-12): ClubRig lights it with its
                  fan, Dim while the beams are off, and RaveRig colours it in
                  the matching lens colour, the accent while any lit beam
                  takes it; and lerps each glow part
                  and corona light from its built white toward the accent's
                  lens colour by HaloShow's accent share (none at Club, where
                  the halo stays white), in Rave_ColorSteps steps. For the
                  frame a new accent is handed to ClubRig its own fixtures
                  show white, so the old and new never show together. Back at
                  Normal every colour is put back as built. Offline tests:
                  studio/club/tests/rave.sh (ClubRave, Kit, and ClubRig with
                  RaveRig on a mock rig against today's ClubRig) and
                  halo.luau. The cones (brief 18 items 39 to 42, the user: "I
                  wanted the cone lights to individually flash the light cone
                  itself on their own independent control";
                  Kit.ClubLife.Rave.Cones, ClubRave.cones): with Cones.Enabled
                  on, at Club, Rave and Event RaveRig sets every moving head
                  (the halo's and its four floods, Kit.Detail.HALO_FLOODS) and
                  par through ClubRave.bus, which ClubRig's hook reads while
                  it answers RaveRig: each head's level (its light, lens and
                  visible beam at Shaft of it), aim, white or the room's
                  colour, the heads' speed and opening, and each par's level
                  and colour (the pars never move). The cones flash alone or
                  in pairs (Cones.GroupMin 1, GroupMax 2, brief 18 item 45), a
                  new split each look, each group one flash and one aim, with
                  no mirroring (Cones.Mirror false): every cone is its own
                  place, in order round the halo from the DJ's end. (Mirror
                  true pairs each cone with its mirror across the pit's middle
                  line, RaveRig's nearest cone to its mirror image, and runs
                  one half, the other mirrored.) The lasers keep their
                  mirrored groups of 2 to 4. One
                  look a phrase (LookBars) from the level's Looks, never the
                  lasers' look then, so the room runs two: stabs (Density of
                  the groups each step, aims snapping every SnapBeats),
                  alternate (groups a step each in turn, snapping to a new aim
                  as they go dark), chase (one group a step round the rig),
                  scan (every group flashing, half sweeping, half holding),
                  cross (sweeping between their own end and the far end, so
                  the halves cross) and fan (opening from the middle out
                  across the far half and back). A flash snaps on to its peak
                  on its step and fades into the Glow (a dim light and faint
                  beam, never dark) over Decay beats, within the beat. The
                  peak is the level's Peak by the track's energy
                  (ClubRave.conePeak): BreakPeak of it through a break, rising
                  with the build to full on the drop, full through a drop, and
                  with no map from SwellPeak of it to full with the swell. The
                  flash grid: Club half time (Step 2), Rave the
                  beat, Event the half-beat, each doubled until a step lasts 1
                  / FLASH_CAP_RATE (CapMode "Rig", brief 18 item 42; "Cone" keeps the
                  half-beat and gives each group a turn, so no cone flashes
                  faster than the cap). At most Cap of the cones flash in a
                  step (Club 0.35, Rave 0.5, Event 0.75, never under the
                  largest group). Aims are mostly up into the haze at Air of
                  the heads' height across the crowd, down on the floor for a
                  look with chance Down (0.25), ClubRig keeping its tilt
                  limit. Each drop: dark for GapBeats before a mapped one,
                  then every cone on its first step from the drop for
                  HitBeats, past the cap (the all-cone hit), then the looks
                  again. The special moments (brief 18 item 51, the user:
                  "under special circumstances, the cones do coordinate like
                  very fast sweeping drawing a circle"; ClubRave.moments,
                  ClubRave.moment): the only time the cones aim together
                  (Cones.Aim is false, brief 18 item 45: everywhere else the
                  heads keep ClubRig's own scan, speed and opening and only
                  flash; the looks' aims here apply with Aim true). A moment
                  starts on each peak drop of a track's cue map, and at Event
                  on any other drop with chance MomentEventChance (0.25, drawn
                  from the drop's time, so every client agrees); a drop inside
                  a running moment starts none, a track with no map has none,
                  and reduce motion (Normal) has none. Each runs one shape,
                  never the last one's: circle (every head, the VIP heads and
                  floods too, tilts out to its own bearing on a true circle
                  MomentRing 1.25 of the pit's short half round its middle,
                  the set spinning), fan (each head aims across the pit at its
                  own side and sweeps the pit's length, one after another from
                  west to east, then back east to west) or eight (a figure
                  eight through the pit's middle along its length, the heads
                  strung a quarter lap along it). The heads move as a real
                  fast beam fixture (the user: "a 0.1 snap would not be
                  possible"): at most MomentPanSpeed 360 and MomentTiltSpeed
                  270 deg/s (Kit.ClubLife.Rave.Cones.MomentSpeed, their share
                  of ClubRig's own caps), speeding up and slowing down at most
                  MomentAccel 1800 deg/s/s (ClubRave.slew, run by ClubRig's
                  hook; it lands on a held aim and keeps it still). A shape laps every ClubRave.momentLap beats: the
                  fewest whole beats in which the circle turns no head's beam
                  faster than MomentPanSpeed (ClubRave.momentFactor: fastest
                  where the circle passes nearest under a head, inside, on or
                  outside it, the halo's outer oval reaching 15 to 30 studs
                  out), over the level's MomentPace (Club 0.5: half speed);
                  about six or seven beats at Rave and Event. The
                  heads move in black into the shape's first pose through the
                  drop's dark gap beat (GapBeats; with no gap,
                  MomentBlackBeats 0.5 before it) and light on the drop
                  already in it. The moment lasts MomentPhrases (one phrase, 8
                  bars) from the drop, every cone on at MomentBase and pulsing
                  to the flash peak (conePeak) every beat, doubled until a
                  pulse lasts 1 / FLASH_CAP_RATE; its aims up at Air of the
                  heads' height. Then over MomentEaseBeats (two bars) each
                  head's aim blends on a half cosine from the shape's into
                  ClubRig's own scan target (ClubRave.bus.blend, read by
                  ClubRig's hook), with no jump, while the cones run their
                  looks again. For a look, a player attribute named by
                  MomentForce ("RaveMoment"), set on the client to a shape's
                  name, starts that moment a gap beat later.
                  Every flash, on, off and snap falls on a step and every
                  turn on the half-beat grid. Each group white or the
                  accent (about Rave_AccentLit of them; all of them in a
                  peak's red), where the level's wash takes the accent. The
                  VIP heads join the looks (VipJoin; off, they keep ClubRig's
                  ledge sweep through its half of each VIP period). With
                  reduce motion (Normal) ClubRig's own show runs, the heads at
                  most CalmSpeed (0.25) of their speeds. With Cones.Enabled
                  off the heads and pars run ClubRig's own show with the
                  accent's colours and ClubRig takes the floods (the last
                  ClubLife RaveCone_Floods heads) out of its show, dark and
                  still. The DJ front light (DjFront, a SurfaceLight on the
                  console's DJ side in the LED white) lights the DJs' faces at
                  either setting: RaveRig keeps it at the music's fill
                  (ClubRave.cone: Fill, a kick each beat, a chase through a
                  drop, dark on the gap beat and full on the drop), never
                  under the level's DjFloor, in the accent only DjAccentBeats
                  from a drop; at Normal it stays as built.
ECLIPSE blasts    CO2 jets and confetti, particles on each client only
                  (b4 features item 2; ClubBlasts and ClubBlastsWire,
                  RunContext Client, in ReplicatedStorage.DalbitClub;
                  values ClubBlastsConfig). On every peak drop of the club
                  set's cue map (ClubPeaks, the same once-on-its-time and
                  skip-on-a-seek rule as ClubRig's cues, against the set's
                  TimePosition), every night, Co2.Nozzles jets blast
                  straight up for Co2.Seconds from invisible anchored parts
                  on the lower floor just in front of the DJ console's pit
                  face (Plan.DJ_CLUB's west face), in the club's LED white
                  with the haze's texture. On an event night's peak drop
                  (SkySync's Event) confetti also falls for
                  Confetti.Seconds from just under the rig over the pit
                  (Plan.DANCE less Confetti.Inset each side): tumbling
                  squares in the LED white and in ClubRig's wash colour
                  (violet, or red on a red peak; ClubLife's WashColor,
                  followed as it changes), each piece vanishing before it
                  reaches the pit floor, so nothing settles. The staff's
                  CONFETTI cue fires the same fall on demand
                  (ClubBlasts.confetti()). A track with no cue map has no
                  blasts. With the player's reduce motion on every rate
                  and the jets' speed run at ReduceShare; nothing flashes
                  or emits light. Offline test:
                  studio/club/tests/blasts.luau.
ECLIPSE LIGHTS    The staff's LIGHTS cues (b4 features design item 1),
                  on the STAFF panel's LIGHTS row (the sky panel's), which
                  calls ServerScriptService.DalbitClub.ClubLights.request
                  with a kind (ClubLightsNames.KINDS, in the row's order):
                  BLACKOUT DROP, STROBE BURST, LASER SWEEP, FOG BLAST, AUTO,
                  CONFETTI. They work on event nights too. ClubLights
                  publishes the cue on ReplicatedStorage.ClubLife as
                  LightsKind, LightsAt and LightsUntil (server time; Until
                  is At plus ClubLightsConfig.Span); a new cue replaces the
                  one running and AUTO clears it. CONFETTI and FOG BLAST
                  each have their own channel, LightsConfettiAt and
                  LightsFogAt (server time), and run beside the running
                  cue, never ending it. A kind that isn't one is
                  refused (false, no warning). Every kind follows the
                  venue: pressed inside the stadium's Zone (VenueAt on the
                  root part) it stamps the same attributes on HanmadangLife,
                  which StadiumBlasts (CONFETTI, FOG BLAST) and
                  StadiumLightsCues (the rest, AUTO clearing them) show;
                  anywhere else it stays on ClubLife. In the stadium, over
                  ClubLightsRules' timing and on the rig's own session:
                  BLACKOUT DROP holds the heads (still moving with the
                  show), cones, lasers, strips, bars and DJ front lights dark,
                  the washes and cabinets off, until the next
                  mapped drop's lead (or its give-up), then all return at
                  once; STROBE BURST flashes the strips and bars and the
                  bars' strobe lights (StadiumStrobes) for 4 s at the rig's
                  3-a-second cap, counted from its LightsAt (under reduce
                  motion the strips and bars hold steady and the strobe
                  lights stay off), and holds the heads, cones, lasers, washes and
                  cabinets exactly as they stand (level, pose, colour) so
                  that gate is the only flash there; LASER SWEEP is the laser
                  engine's venue sweep, forced from the next downbeat for its
                  bars (LaserForce.read of the cue's Kind and At; brief 51
                  item 39), nothing under reduce motion. The show still steps beneath; no music or
                  the session's end clears it, and a client arriving
                  mid-cue takes it on the next frame. It sets
                  ClubLightsRunning too, never ClubLightsSweep.
                  On each client ClubLightsRig
                  (ReplicatedStorage.DalbitClub, RunContext Client) shows it
                  through ClubLightsRules, and is the only runtime writer of
                  the rig's Cue: BLACKOUT DROP sets Off until the next
                  mapped drop's lead (CueLead and DropMargin 0.15 s before
                  it), then Music, so ClubRig's drop fires everything at
                  once; with no drop ahead (or no cue map) it gives up after
                  32 s. STROBE BURST sets Strobe for 4 s (ClubRig keeps the
                  3-a-second cap; with reduce motion the strobes glow steady
                  as under any Strobe). LASER SWEEP sets the local player's
                  ClubLightsSweep for 8 bars at the track's tempo (15 s with
                  none): RaveRig runs at Rave at least and every laser group
                  lights and sweeps in unison (one swing, tilt and period,
                  each group in its place); with reduce motion RaveRig stays
                  at Normal. FOG BLAST blows each haze machine's nozzle
                  emitter at FogRate 30 a second, FogSpeed 4 studs a second,
                  for FogSeconds (6 s) from its LightsFogAt
                  (ClubLightsRules.fog; a client arriving mid-puff blows for
                  what is left, a new press starts it again), then its own
                  rate again, whatever cue runs or ends. CONFETTI fires the
                  confetti burst once per new LightsConfettiAt (within
                  ConfettiWindow, 1 s) through ClubLightsRig's burst hook,
                  ClubBlasts.confetti (before ClubBlastsWire starts the
                  blasts it warns once and skips). While a cue runs the rig
                  sets the local player's ClubLightsRunning to its kind
                  (unset when it ends), which the STAFF panel lights. When a
                  cue ends the rig's Cue goes back to Music; a rig streaming back in takes the
                  running cue again on the next frame.
City lights       CityLights (ReplicatedStorage.DalbitSky, RunContext
(phase 5d)        Client; DECISIONS 5d-5, 5d-24) wakes the skyline's lit
                  floors (section 16) by the ClockTime SkyCycle shows, so
                  staff cues carry them. Only Transparency changes, so an
                  off panel shows its tower's own glass. A floor line (a
                  tower's lit panels and their people at one floor)
                  hashes to a number: below ContextPlan.CITY's
                  on_at_start it is lit at every hour, the rest come on
                  one by one across its tier's window (near and the own
                  tower first, mid later, deeper in the haze), every one
                  lit by CITY.full_by; the crowns' lanterns and finials,
                  the junction rooms, the sky bridges and the
                  conservatory ring light at their own times
                  (CITY.features); at sunrise they go dark in the reverse
                  order (each at the mirror of its hour). The
                  mast and the taxis' lights stay on. By night the lit
                  panels warm from Kit.Palette.Glow toward
                  Context.Finish.NightGlow in steps
                  (Kit.Atmosphere.CityGlow); people keep their colour.
                  Its roots: Workspace.DalbitContext (the context) and
                  Workspace.DalbitSeoul.Towers (the Seoul district's
                  towers, on the own tower's window), each found on its
                  own by ReplicatedStorage.DalbitSky.CityRoots without
                  waiting: an absent root is silent (one idle listener)
                  and is picked up when it appears or streams in. Each
                  root keeps its own floor lines.
Cloud deck        Weather (ReplicatedStorage.DalbitSky, RunContext Client;
(phase 5d)        DECISIONS 5d-14, 5d-25): nine banks of slow puffs in a
                  3 x 3 grid of 900-stud cells centred on the plate, the
                  deck as seen from z -220 to -400, under the taxis
                  (ContextPlan.CLOUDS). The puffs (the engine's smoke
                  texture, Kit.Detail.HAZE_TEXTURE, 90-160 studs) live
                  15-20 s, inside Roblox's particle life cap, at a rate
                  that keeps about 45 alive in each bank, patchy by bank;
                  they drift on Kit.Atmosphere.Wind (toward bearing 100,
                  Seoul's westerlies) and take the hour's colour. Each
                  bank is filled at join.
Rain              One rain everywhere, StreetRain's (Street rain below),
(phase 5d;        while it rains (section 9): streaks falling Rain.Streak's
brief 66)         lean (10 degrees off the vertical) with the wind,
                  splashes where they land, and drops on the outside of
                  every glass pane whose outside faces open sky, only
                  near the camera, that sit, then slide and stretch down
                  the glass. Every rain particle is VelocityParallel with
                  a negative Squash, which stretches it along its fall (a
                  positive one stretches it across). Values in
                  Kit.Atmosphere.Rain (Drop, Streak; DECISIONS 5d-30) and
                  WeatherConfig.Street.
Sky mask          ReplicatedStorage.DalbitSkyMask, made at Edit time by the
(brief 66)        skymask build (ServerStorage.DalbitContext.SkyMask): the
                  height of the highest solid surface over every 2-stud
                  cell (SkyMaskGrid, pure; test
                  studio/sky/tests/skymaskgrid.luau) and the glass faces
                  whose outside has open sky (WetGlass, pure; test
                  studio/sky/tests/wetglass.luau). Each client reads it
                  once (SkyMaskLive): a point is covered when something
                  solid stands over it. The rain falls only where the mask
                  is open and the rain sounds read the same cover, so
                  sound and rain agree; no mask in the place means no
                  rain, warned once.
Sky carriers      The deck's banks are made on each client from frames the
                  server derives from Plan and publishes on SkySync, so the
                  Building's and the context's snapshots never change.
                  RainParts (ReplicatedStorage.DalbitSky) makes the
                  carriers for the deck and the rain alike, and the rain's
                  three looks.
Lightning         Lightning (ReplicatedStorage.DalbitSky, RunContext Client;
(brief 34)        WeatherConfig.Storm.Bolt): at each change of SkySync's
                  FlashAt (section 9) the flash's bolt (StormPlan.bolt from
                  FlashAt, the same on every client) shows inside the cloud
                  deck below the junction, a main stroke and a branch from
                  a pool of Neon parts under the camera, lit in two strokes
                  with a dark flicker between; with the player's REDUCE
                  MOTION on it holds lit without the flicker.
Street rain       StreetRain (ReplicatedStorage.DalbitSky, RunContext
(brief 34;        Client; WeatherConfig.Street), the one rain: while it
brief 66)         rains (RainLevel) and the sky mask is read, each time the
                  camera has moved Street.replan studs it plans the rain
                  round it (RainPlan, pure; test
                  studio/sky/tests/rainplan.luau): a dense near ring of
                  streaks with splashes where they land and a sparse far
                  ring, so rain shows past a hall's glass, each streak
                  box only where every leaning path from its top to its
                  landing stays above the mask. It adds a drop carrier
                  on each wet glass face within Rain.range (at most
                  Street.glassCap) and puts them all on a pool of
                  carriers it reuses (RainPool, pure; test
                  studio/sky/tests/rainpool.luau): about 30 near and 20
                  far streaks and 30 splashes over open ground. Their
                  rates are scaled by the level and, in a storm,
                  Storm.rainScale. Under the Seoul stadium's roof, inside
                  the Building and every other roofed place no rain falls,
                  because the mask covers them.
                  The walkers' umbrellas are section 23.
Drones            ReplicatedStorage.DalbitSky's DroneConfig, DroneShow and
(brief 34)        DroneFlight (pure), Drones (RunContext Client) and
                  ServerScriptService.DalbitSky.SkyDrones: two mirrored
                  swarms of 600 neon spheres each (no lights) over the city,
                  the south one about plan (-70, -920) at z 400, seen from
                  the portal's south end, the north one
                  about plan (170, 900) at z 800, seen from the portal's
                  north end (DroneConfig.Swarms; the drones' tests keep
                  each swarm's whole flight 40 studs or more from every
                  tower and air-taxi route). A show rises as scattered stars,
                  forms the full moon, the 달빛 MOONLIGHT wordmark, a grill
                  table with rising wisps and a heart, then scatters into
                  stars and sinks away (DroneConfig.Sequence), each shape
                  up to 1,440 studs across and 800 tall (DroneConfig.Scale
                  times the base box): LED white, warm gold in the moon and
                  the embers, fading in as it rises and out as it sinks.
                  The wordmark is one line: 달빛 stands taller than the
                  MOONLIGHT cap height (centred on its middle) in plain
                  jamo with open sky between strokes, and its strokes
                  carry more drones per stud than the Latin's
                  (DroneConfig.Wordmark's styles), so the Hangul reads
                  as lines.
                  Each sphere is 8 studs with a soft self-lit glow facing
                  the camera (a BillboardGui with the engine's smoke puff,
                  DroneConfig.Glow). Each drone flies its own way
                  (DroneFlight): in a 6 s move it takes off at its own
                  moment, flies a gentle curve, passes its place a little
                  and brakes back; it drifts all the time on its own small
                  wobble, a shared breeze and gusts that sweep across the
                  shape as a wave, its glow twinkling faintly as a gust
                  passes. Reduce motion changes nothing in the show.
                  A show is SkySync's DronesStart and DronesEnd
                  (server times, DronesEnd written first; live between
                  them, DroneShow.live), one at a time: the server starts
                  one so its middle is each event night's middle
                  (DroneShow.slot and due), and staff start one from the
                  DRONES action or /drones and end the live one early from
                  its STOP or /drones off (SkyDrones.stop: DronesEnd moved
                  to now, DroneShow.cut; a stopped event night's show
                  stays shown) (section 15). Each client makes
                  the parts once, anchored and non-colliding, in a folder
                  that stands in the Workspace only while a show is live,
                  and moves them all with one BulkMoveTo a frame from
                  DronesStart; every drone's flight and drift come from
                  its index, the config's seeds and the show's clock, so
                  every player sees the same show; nothing runs between
                  shows.
City screens      CityScreens (ReplicatedStorage.DalbitSky, RunContext
(brief 34)        Client; ScreenConfig and ScreenContent, pure): the LED
                  screens on the city's towers are the context build's
                  parts tagged CityScreen (BuildNames.CityScreens: FarSouth,
                  FarNorth and LotusStar). As one streams in it gets a
                  self-lit SurfaceGui in the house look (Kit.Display's
                  black glass, a margin and padding, HudText), destroyed as
                  it streams out. The landscape screens show one row; the
                  Lotus Star's portrait screen shows one short word, its
                  letters stacked one a line like a Korean vertical sign.
                  Every screen shows the same slot at once on the server's
                  clock (ScreenConfig.Rotation): the time and the weather,
                  the countdown to the next event night, the drone show
                  while one is live, and ads for invented 2100 brands
                  (Hanulgo air taxis, Guksu 9 robot noodles, the Gureum
                  tea house) and Moonlight itself (ScreenConfig.Ads). It
                  redraws only while a screen is streamed in.
NPC animation    NpcAnimPlayer (a Script with RunContext Client,
(brief 61        studio/npc/client) plays every body tagged
item 242)        NpcAnimNames.Tag.Body on each client, all on that client's
                  ListenerClock: the body's slots (Act, Over, Pose, Shot,
                  Walk, Path and Seed, as the server publishes them through
                  NpcAnimSlots), the base gait (NpcGait from the replicated
                  velocity, with Sit, HipHeight and the tipsy sway) and the
                  anchored walks, from their Path records. The server
                  publishes the records and plays nothing; it writes only an
                  anchored walk's start and end poses. A playing track that
                  is off its place by more than the jump tolerance is
                  re-placed (NpcAnimSlotRun). The record format's
                  home is NpcAnimRecord (version 2, with a track for a
                  Music record and a venue for the music it follows).


14. SOUND
---------
Zoned: a muffled hum and now and then a lift's chime in the lift lobbies;
water and the DJ in the entrance hall; a sizzle at every grill table, a
murmur and quiet music in the dining zones; kitchen bustle by the pass; wind,
leaves and the city (far traffic, gusts, the air taxis' hum) in the portal;
deeper, slower music and a bar crowd through the whole of HWA; the club's set
behind its doors; low and close in the speakeasy, with its fire
and the gramophone's crackle; rain on the glass in a shower; footsteps by
floor material everywhere. Nothing sounds when anyone sits, player or NPC
(the user, DECISIONS 5d-20); a grill's sizzle still rises while it is used.
Systems.Sound builds it (Building/Sound) with the Audio API from Kit.Sound:
Roblox audio-library assets only (licensed partner audio, no uploads), each
with its library name and why it is used. Per zone (Kit.Sound.Zones) a hidden
carrier at ear height (SOUND_Z) at each of its plan points carries an
AudioEmitter (rolling off by the zone's mode between its near and far), and
one AudioPlayer per sound is wired to every emitter of its zone, so they play
in step: looping, or in a oneShot zone (the lift's chime at both lobbies
every 30-90 s; the kitchen's five pan, pot and plate sounds, one every 1.5-6
s) a one-shot the server plays at random. An asset with a lowpass (the far
traffic, cut at 700 Hz to read as 600 m down) runs through an AudioFilter,
and a zone's faded sounds (the walla, the rain, the portal's wind, and the
music zones' music) through their own AudioFader, which the server or
MusicRooms sets. The zones: Lobby, Water, Dj, Dining, Portal, City (the
portal's two open ends), Hwa, Eclipse, Umbra, Fire (UMBRA's fireplace),
Record (UMBRA's gramophone), Rain, RainLower, Lift and Kitchen. The hall DJ
fades evenly (Linear) across the hall side and hangs its one emitter at the
speakers' top (Kit.Sound.Zones.Dj z = Plan.SPEAKER_H, 12 above the floor, in
free air over the DJ and the console's gear; the acoustic simulation would
muffle it at ear height) over DJ_SPOT; the club has eight speakers (the DJ,
the dance floor's corners, the VIP ledge, the service bar and the SW corner's
wall speaker, CLUB_SW_SPEAKER) and sounds within about 4 dB anywhere in it.
HWA's music and bar crowd (DECISIONS 5d-34) reach the whole of HWA at about
the main floor's dining level: Build's hwaPoints spreads its points about
32 apart over the open floor (cells of the floor inside the perimeter wall,
west of the club's wall and south of the north rooms; each at the centre of
its open part, the core, the stair, the centre column, the columns and the
west rooms being holes), and each private room one at each of its tables; Linear
near 16, far 40, the tracks at 0.08 (Kit's HWA_MUSIC; the model in
docs/detail-notes/5d/tools/hwa_field.py). SoundService:
AcousticSimulationEnabled on (walls and floors muffle), DefaultListenerLocation
Character (DECISIONS 5d-1): players hear from the character's head, not
from the camera, which can sit low against a floor.
MusicRooms (DECISIONS 5d-33, 5d-35): one music zone at each spot. Every music
zone's music runs through its fader (<key>Fader), and the club's also through
a low-pass AudioFilter; MusicRooms (Building/Sound, a client script) sets them
on each client every 0.2 s by where the listener is (the character's head;
the camera while there is no character), each change a short linear tween.
The floor: the head's height from the lower ceiling to the main floor's
level weighs the main floor's zones (Dj, Dining) against the lower floor's
(Hwa, Eclipse, Umbra), so neither floor hears the other's music and the
stair's upper flight crosses between them (the sky's exposure blend starts
at the same lower ceiling but tops out at a standing head, MainEye, which a
head never reaches on the floor itself). The room (Kit.Sound.Rooms, rooms
from Plan in Systems.Sound): the hall DJ plays in the hall side (west of the
hall's east water channel, x 104, and east of it south of the way to the
portal door, y 90, all below north dining's rafts' south edge, y 172: the
hall, the lift lobby, the kitchen and core-side dining); Dining, the main
floor's first zone and so its rest, plays in the dining rooms, the wind portal
(its emitters sit at the portal's two halves, so the dining walla bed is heard
there too) and anywhere else on the main floor. ECLIPSE plays in the club box (Kit.clubBox:
ECLIPSE and its vestibule; ClubLife's ClubMin..ClubMax is the same box),
UMBRA in its room, HWA everywhere else on the lower floor. A crossing fades
over 1 s. ECLIPSE's set plays at one level 16.3 dB down (Kit.Sound.Muffle's
level, brief 61 item 194.2): its nine emitters sum in step, so the dance
floor peaks near -1 dBFS. Outside its room the club is heard only through an
open door into the listener's room (the flush door for HWA, UMBRA's bookcase
for UMBRA; DoorSwing publishes each door's Open attribute): 2500 Hz at 0.8 of
that level at the door's opening, fading evenly to nothing 24 studs from it
(Kit.Sound.Muffle); with the doors shut nothing of the club is heard outside
it. ClubRig and ClubShake read the player before the fader.
Grill sizzle (DECISIONS 5d-11): Build.sizzle, run after the zones, finds
every grill table with the seating response (64) and every communal trench
section (11, in Lower), each carrying its grill's top as SizzleAt
(Furniture.seatResponse; communalGrills for a trench section, which has no
seated response and no smoke, F19). Per floor a chunk Sizzle_Main or
Sizzle_Lower in Building/Sound holds one looping player per
Kit.Sound.Sizzle loop (three library sizzles) and at each grill a hidden
carrier with an emitter (near 3, far 18) and its own fader at rest (0.35);
the loops are dealt so neighbouring grills play different ones and never
phase. The table's ObjectValue Sizzle names its fader, and SeatResponse
eases it to seated (1) with the hood while anyone sits there. Run
Build.sizzle again after rebuilding a zone with grills.
Walla (DECISIONS 5d-11): a murmur bed in Dining, Hwa (the bar crowd) and
Umbra, each through its fader, built at the floor (Kit.Sound.Walla, 0.35):
an empty room still murmurs. 6a sets WallaLevel (0..1, from the zone's
seated count) on Sound_<zone>, and the server eases the fader over 3 s to
floor + level x (full - floor).
Air taxis: TaxiMotion makes each craft's hum (an AudioPlayer and an emitter,
near 40, far 500) on each client from the Taxis model's Hum attributes
(Kit.Sound.TaxiHum, written by Context.taxis: two takes of one drone, the
craft taking them in turn; section 20).
The updraft's gust (brief 30): each client plays the portal's Gusts as a
one-shot at a character the updraft carries, an AudioPlayer in its root wired
to an emitter there, rising in and fading out over the carry, once per carry;
a character's sound, so in the Effects group (section 32).
Doors (DECISIONS 5d-17): Walls.swing gives each swing door an emitter on its
leaf and two one-shot players, DoorOpen and DoorClose (Kit.Sound.Doors),
which DoorSwing plays on every swing after its silent closing at run start:
the flush door and the four restroom doors a heavy door and its latch
(Flush), UMBRA's bookcases a wood creak (Bookcase). The portal's sliding
glass is parked and makes no sound. A swing door's prompt reads OPEN
(Kit.SwingDoors.ActionText), set on every swing door at run start by
ServerScriptService.DoorWords (the built prompt keeps Walls.swing's word).
Footsteps (DECISIONS 5d-9): Roblox's own footstep, varied by the floor's
material (Kit.Sound.Footsteps: Crisp stone, slate, marble and glass; Wood;
Soft fabric and leather; Grass; Metal; each a volume and a speed as
multiples of the engine's), for every player's character on each client
(Footsteps scales RbxCharacterSounds' Running); a model tagged DalbitNpc
(6a's NPCs) gets its own Running player and emitter from the engine's
footstep file, played while it walks over a floor and isn't seated.
Rain (DECISIONS 5d-15): zone Rain (rain on the window, at the main floor's
dining rafts and the portal's halves) and zone RainLower (quieter, at the
private-room tables along the lower floor's north and west glass), their
faders 0 as built; every 0.5 s the server sets them to the rain level
(ReplicatedStorage.DalbitSky.RainLevel, the sky's own formula) and lifts the
portal's wind by up to half.
Playlists (DECISIONS 5d-4, 5d-10, 5d-36): each music zone's player (Dj,
Dining, Hwa, Eclipse, Umbra) plays the tracks of its Kit.Sound.Rotation
list, its Kit.Sound.Playlists list (four or five each) and, for ECLIPSE,
its hard techno set too, in a server shuffle (DalbitSound.Shuffle: every
track once before any repeats, never one twice running), timed on the
server clock; every client seeks to the shared moment, late joiners
included. ECLIPSE's normal night mixes in its Kit.Sound.Party list (the
five hard techno tracks, DECISIONS 5q-b3-5) at Kit.Sound.PartyShare, 30%
of the plays (of plays, not of time), and never plays one hard track right
after another; the club set takes the rest. The next track is loaded 20 s
(Kit.Sound.Sync.lead) before the current one ends, on the server and, from
its NextAsset attribute, on every client, so the change has no gap; one that
doesn't load is dropped and the next drawn. The tracks were picked by
length, library and title; the user's Play review is the audition.
Staff music controls (phase 5q, DECISIONS 5q-b3-1): the hall DJ, HWA,
ECLIPSE and the stadium (Kit.Sound.Staff; not the dining rooms or UMBRA)
take skip, pause
and resume, and pick a track, server-wide, from the STAFF panel or /music
(section 15). A skip plays the track after the one playing in the zone's
list as the STAFF panel shows it, wrapping at the end (presses in a row
walk the list); between tracks the shuffle carries on from it, never
replaying it straight after (Shuffle.after and Shuffle.played). A pause
sets the player's PausedAt (the seconds reached) and
stops it, and calls off the next track's preload; every client holds its
copy there. A resume sets TrackStart that far before now and clears
PausedAt, so every copy plays on in step, and the next track loads on time
from the new start. A skip or pick starts its track, paused or not, one
reach (Kit.Sound.Sync.PressLead, 0.6 s) after it has loaded, so the
press lands on its first frame. Each playlist player
carries NextStart, the server time the next track starts, as soon as it is
known: its natural end (TrackStart plus the length) at every start; for a
skip or pick, one reach after the load (cleared while it loads); one reach
after a late load past the planned end; none while paused (a resume
publishes it again) or while the built track loops. TrackStart is the
real start (Transport.nextStart, pressAt, nextAt, offset). ClubRig
doesn't step ECLIPSE's cue reader while PausedAt is set, so no cue fires in
a pause and the map carries on from the same place. A seek (a Studio and
staff test hook, server only: a number set on ReplicatedStorage.SoundSync
as Kit.Sound.Staff.SeekAttribute and the zone, Seek_Eclipse, from the
Server command bar; the music Script clears it; the pick hook is the same with Kit.Sound.Staff.PickAttribute,
Pick_Eclipse, holding a track key the music Script plays through Playlists.pick) moves the zone's track to
that many seconds in, or from its end when negative (Playlists.seek,
Transport.seek): TrackStart that far before now, the player's
TimePosition, NextStart and the next track's preload as a resume sets
them; while paused, PausedAt moves there. Clients take it as a jump:
MusicSync re-seeks, the cue reader skips the passed cues, DjGear plans
the mix and drops from the new start. The crossfade hook is the same with
Kit.Sound.Staff.FadeAttribute (Fade_Dj, seconds): it sets the zone's
crossfade through Playlists.fade, and zero or less takes it off. A
crossfade's tail (MusicFade) carries Kit.Sound.Sync.tailTag, not the
music tag, so the Mixer files it under the music slider while MusicSync
and MusicState pass over it. The house's event mode swaps
the hall's and ECLIPSE's lists for Kit.Sound.Party (ECLIPSE: the hard set
alone, EclipseIndustrialHeartbeat, EclipseGravityPulse, EclipseDarkMatter,
EclipseAcidWasteland and EclipseHardstyle; the hall: DjPartyMesmerize and
DjPartyMoon) and back, to the normal mix; the shuffle's rounds carry
across the swap, so a track played in the event isn't drawn again until
the rest of its set has played; a track off a zone's
Kit.Sound.Rotation list plays at that zone's built track's volume. Every
track ECLIPSE plays has a cue map (Kit.ClubLife.Cues), the hard set's too
(their ear check pending); a track with none runs ClubRig on its loudness
detector. Every one has a tempo too (Kit.ClubLife.Tempo, asserted in Kit).
Placed zones (brief 42): a music zone whose player a context constructor
builds outside the Building (Kit.Sound.Placed, never Kit.Sound.Zones). The
constructor sets the zone's name as the player's Zone attribute
(Kit.Sound.PlacedZoneAttribute) and then tags it Kit.Sound.PlacedTag; the
server (DalbitSound.PlacedZones) finds each placed zone by them on its own,
now or when it is tagged later, before the house zones' waits, so a place
without it never holds up the house zones; one not found PlacedWait (60 s)
after the music starts warns once and is still looked for. Once found it is
a zone like the others (its SoundSync tag and attributes, the staff's verbs,
seek, setList). Hanmadang, the Seoul 2100 stadium: its list is its festival
set then ECLIPSE's club set, and its party list its hard set then ECLIPSE's
hard set, mixed into normal nights at Kit.Sound.PartyShare 0.4 (each track
at ECLIPSE's club volume); its emitters, which the stadium's constructor
builds round its ring, roll off Linear, near 60 and far 340, so the whole
ring reaches the floor's centre and the sound fades out across the plaza.
The house's event mode and event nights
never switch it (VenueCrowdRules.houseParty); the stadium's own event (the
STAFF panel's EVENT on its CROWD row, section 15) puts its party list in
force and its Kit.Sound.Rotation list back (Playlists.setList).
Street soundscape (brief 34): StreetAmbience (server) places emitters from
DistrictPlan's points, grouped by cell into models in Workspace.DalbitStreetSound
(StreetSoundConfig's values, StreetSoundNames' names, StreetSoundRules' points):
market chatter and stall sizzle, the moon pool's water, street EV hum and wind,
and a far siren now and then. None is in Kit.Settings.Groups, so all sit under
AMBIENCE. The crossings' chime when a walk starts is in
studio/context/StreetSound.client.luau (b3's file; DistrictSound copies it, so a
change reaches the place with a district rebuild).
Weather sounds (brief 34): WeatherSound (server) publishes the place areas and
the drone hum points on ReplicatedStorage.SoundSync.Weather: Areas holds
ProfileAreas' boxes in their Order, each with its Min and Max and, for a framed
box, its frame (DalbitShared.FrameAttributes: one number attribute per field);
Hum holds each hum point's world At (WeatherSoundRules.humPoints). Each box is
on its own frame: ECLIPSE, UMBRA, the portal and HWA's two floors on the
building frame (Kit.Building), the SkyGarden area on SKY GATE's park's (the
park page's BOX on its FRAME, ServerStorage.DalbitContext.SkyGateParkPlan),
and the stadium and the street as world boxes on the site. The client's
WeatherPlace takes a point into each box's frame and tests it there, as the
server's ProfileAreas does. With no park page in the context WeatherSound
warns: no SkyGarden box and no park hum. The client WeatherSound wires four
parts, all under AMBIENCE. ThunderSound plays thunder on SkySync FlashAt and
FlashStrength, its reach by place: full in the portal, the SkyGarden area (SKY
GATE's park), the street, the stadium's open air and the open air; muffled on
the main floor and anywhere else under cover, no louder than muffled; faint on
the lower floor and in UMBRA; none in ECLIPSE. Cover is the rain's own rule:
the sky mask (SkyMaskLive.covered, WeatherPlace.roofedAt), so sound and rain
agree. DroneHum hums from DronesStart to DronesEnd at the portal's two
open ends (an ear's height, Kit.Detail.SOUND_Z, over the main floor) and at the
park page's two HUM points (GardenSouth, GardenNorth) on its FRAME.
SKY GATE's park's own sound is SkyGateParkSound (ServerStorage.DalbitContext),
which Build5o.context builds into the context after Context.build, so every
context swap rebuilds it: Kit.Sound.Outdoor's Wind along the page's EDGES, Water
over its POOL and at the stepping stones' middle, and Garden over the planting
inside its GUARD less the DECK (birds by day, insects at night, faded on each
client by DalbitSky's DayNight), each point taken into the world through the
page's FRAME. With no park page it builds nothing and warns.
BuskerSound plays the guitar on parts tagged DalbitBusker while their Playing
attribute is true. WetSteps (the Footsteps script's) gives steps on outdoor
floors with no roof overhead, and not under the sky mask's cover, the wet
group while it rains.
Runtime scripts, not building geometry (Rojo maps them from studio/sound/):
  ServerScriptService.DalbitSound  Playlists (ModuleScript: the shuffle;
        skip, pick, pause, resume and setList for the staff and a phase 6
        DJ; Playlists.staff(verb, zone, key) runs a Kit.Sound.Staff verb; it
        writes each music player's Zone attribute beside its SoundSync tag),
        PlacedZones (ModuleScript, pure: the placed zones' finding by tag,
        which studio/sound/tests/placedzones.luau tests),
        PlaylistRules (ModuleScript: the pure transport state machine
        Playlists runs on, which studio/sound/tests/playlistrules.luau tests),
        Shuffle (ModuleScript: the draw, pure, which
        studio/sound/tests/shuffle.luau tests), Ambience (ModuleScript: the walla, the rain faders, the
        one-shots; publishes Footsteps), StreetAmbience (ModuleScript: the
        street emitters), WeatherSound (Script: publishes the weather
        places) and Sound (the Script that starts Playlists, Ambience and
        StreetAmbience).
  ReplicatedStorage.DalbitSound    MusicSync, Footsteps and WeatherSound
        (Scripts with RunContext Client), Transport (ModuleScript: the pause
        and resume arithmetic MusicSync and Playlists share), MusicState
        (ModuleScript: the one reader of a music player's state for client
        and server: read, watch by Zone, changed), SoundNames,
        the street modules (StreetSoundConfig, StreetSoundNames,
        StreetSoundRules) and the weather modules (ThunderSound, DroneHum,
        BuskerSound, WetSteps, WeatherAudio, WeatherPlace,
        WeatherSoundConfig, WeatherSoundNames, WeatherSoundRules).
  ReplicatedStorage.SoundSync      the values the clients read: the
        playlist tag and seek tolerance, and the Footsteps Configuration;
        each playlist player carries its Track, TrackStart, PausedAt
        (while paused) and NextAsset attributes; for the STAFF panel,
        Track_<zone>, Paused_<zone> and List_<zone> per zone; Weather
        (Areas and Hum).


ECLIPSE LIFE (phase 6e)
Runtime scripts, not building geometry: Rojo maps them and Build.building
does not build them, so the Building snapshot is unchanged.
  ServerScriptService.DalbitClub   ClubLife (Script): reads Kit and Plan,
        publishes the client values, spawns and runs the NPCs. ClubLooks
        (ModuleScript): the 16 pit dancers, Hina and the two B2B DJs
        (Yena, Riku), built by NpcLooks,
        their Part garments (the harness, the chain) by Garments. EventLooks
        (ModuleScript): the 12 event looks, worn by the VIP floor's
        dancers and the Life script's event parties. Both read ClubLookData
        (ModuleScript, pure data): the "Upscale Nightlife" set (5q),
        sleek black, tailored, statement jackets and a few harnesses,
        two women to each man, nothing daytime. B2B (ModuleScript, pure):
        the B2B schedule (below); offline tests studio/club/tests/b2b.luau.
        GuestSet (ModuleScript, pure): a visiting DJ's guest set ("Guest
        set", below); offline tests studio/club/tests/guest.luau.
        ClubDance (ModuleScript): which move each dancer plays, its crowd
        moments, pairs and glowsticks ("Dance draw", below); offline tests
        studio/club/tests/dance.luau.
        ClubberLookData
        (ModuleScript, pure data): the 15 experienced clubbers (brief 18
        item 25; 10 women, 5 men), dark underground looks, all black,
        leather, leggings, minis and combat boots, worn through
        ClubLooks.build; each look flags its accents: chain (the Chain
        Part garment, a fine steel neck chain and pendant) on 5, cap
        (Buddy's Black Cap) on 4, longHair (very long black hair) on 3
        of the 10 women; every hair is black (no brown or auburn).
        Kit.ClubLife.ClubberShare is their share of the ECLIPSE crowd.
        RaveLookData (ModuleScript, pure data; brief 58): the dark techno
        event's looks, Kit.ShowVenues' Crowd.Looks for both venues. Its 8
        crowd looks (5 women, 3 men; no headphones) dress the stadium's
        crowd, ECLIPSE's pit extras and Kit.ClubLife.RaveShare (a third)
        of the pit's regular dancers; its 7 DJ looks are the stadium's
        DJs (Dain, the headliner, then the six hype DJs, the names in
        Kit.ShowVenues.hanmadang.Djs.Cast), each in black headphones. All
        black, charcoal and graphite: tees, hoodies, cargo, caps and
        sneakers allowed, nothing sleeveless, no mesh, fishnets or
        harnesses; the DJs dress a step above the crowd. A thin
        cool-white light line (the LightLine Part garment) marks the 2100
        look: one line on about a third of the crowd, two or three on each
        DJ; Dain wears a white leather jacket so she reads from the floor.
        Offline tests studio/club/tests/ravelooks.luau.
        The show venues' crowds (brief 42 answer 39 item 8): ClubLifeVenue
        (a venue's names, lists and Claims keys from its Kit.ShowVenues
        entry) and ClubLifeVenues (one crowd per venue: ECLIPSE's
        ClubLife; any other through VenueStage, from its plan's geometry,
        its look data module and its zone player); VenueCrowd (a venue's
        dancers held at its crowd level, over CrowdLevel, CrowdFlow and
        FloorSpots), VenueDjs (a counter venue's DJs, over DjRotation) and
        VenueRun (their data from the entry and the plan), all pure, with
        offline tests studio/club/tests/crowdflow.luau, venuecrowd.luau,
        djrotation.luau, venuedjs.luau, venuerun.luau and stadium_e2e.luau;
        DjRoster, DjSwapRoute and DjSwaps (the stadium's DJ swaps,
        all pure, tests djroster.luau, djswaproute.luau, djswaps.luau):
        Kit.ShowVenues.hanmadang.Djs.OnStage DJs are at counters from the cast
        of 7, the rest wait in the plan's DJ green room. Dain, the headliner,
        stays on and keeps walking the deck. At each track change the hype DJ
        on longest walks down and the one off longest takes its counter, by
        the DJ green room's door (held open through HoldOpen for a pass, by
        route position), Gallery A, the pit floor round the Stage spiral's
        landings, the spiral's treads and the deck's lane: all read from
        SeoulPlan. A swapping DJ is an anchored body the server moves along
        that route at its WalkSpeed, upright, feet on the plan's line, on its
        walk track, since pathfinding can't take the spiral; a route that
        can't be built warns once and runs no swaps. The DJ coming sets off
        the walk's length before the change (the route's length over the
        speed, plus any door wait, against the zone player's NextStart) and
        waits a step from the counter until the DJ going leaves, at the
        change; with no change coming it walks back, warned. A play is the
        count of track changes, since the playlist shuffles; a change during
        a swap waits for it to end. A DJ's hype move differs from the others'
        on stage while Dances has enough. Standing, each DJ carries the DjRole
        attribute as ECLIPSE's do: DjPrimary on the headliner, for the clients'
        drop hands-up (DjHandsUp), DjHype on a hype DJ, none on a walk or a
        swap. On a drop each hype DJ plays its drop move and says its hype
        line as the move starts (ClubLifeSpeech.hype);
        VenueDance (the venue's crowd and DJs on one ClubDance controller and
        its music tick, on the venue's shared beat: the crowd's moves,
        moments, pairs and glowsticks by ClubDance's rules, each DJ's act
        drawn by VenueStage at its controller's speed and beat lock; offline
        test venuedance.luau), VenueConfig (publishes the venue's
        Configuration, its tracks' tempos and cue maps, for its clients;
        offline test venueconfig.luau), VenueFloor (the crowd's walks and
        spots: dancers drift among free spots, walk back when pushed past
        SpotReach and face the floor's centre, on DanceStint, ClubLifeDancer's
        one stint rule; FloorSpots.spread and Crowd.Spread lay the stadium's
        spots from the stage out, so arrivals pack round the stage and a full
        crowd reaches the back of the floor, each dancer with a pod of spots
        to drift over, and Crowd.DriftRoom opens those pods at every level), ClubCrowdThrow (a dancer's throw on a peak, both
        venues), DjMix (DjOnAir and DjMixEnd for the deck DJ's gear acts,
        both venues; the clients' DjGear follows the player's venue through
        DjGearVenue and DjGearConfig), DjScreens and DjScreenLevels (each DJ
        screen near the camera shows a level meter and a scrolling waveform
        from the venue's shared beat, both venues, Kit.DjScreens, held under
        Kit.Detail.FLASH_CALM_RATE: a pulse decays and never fills its row),
        VenueSignals (the level attribute and the clock), VenueLooks (a
        venue's look list by name), ClubLifeLevel and ClubLifeExtras
        (ECLIPSE's level and its extras), ClubLifeExit (the lift front's
        way in and out) and ClubLifeSight (whether a player sees a spot).
        The looks split in two (Clubbers.partition): ClubLife's clubber
        dancers wear the first Kit.ClubLife.ClubberDancerLooks (one per
        clubber slot, each gender its share), Life's clubber guests and
        UMBRA's few the rest, so a dancer and a guest are never twins.
  ServerScriptService.DalbitNpcs   the NPC modules every NPC script shares:
        NpcBody (body, animation, seating), NpcWalk (paths, sidestep, seat
        approaches), SeatMemo (each seat's approach floor points, found
        once), NpcLooks (a look to a character: HumanoidDescription and
        restPose), Claims (who holds which seat or pit spot), ClubSpots
        (the pit's dancing spots) and Clubbers (the experienced clubbers'
        rules, below).
  ReplicatedStorage.DalbitClub     ClubShake (camera shake in any show
        venue, the primary DJ's drop hands-up, DjHandsUp) and DanceHud (the
        DANCE disc, everywhere: every dance on the tabs CLUB, HARD and MORE,
        RANDOM, GLOWSTICKS, the SPEED slider and, in any show venue, SHAKE)
        and DanceBounce (the per-beat bounce in the venue the player is in)
        and DjGear (the DJs at their gear): Scripts with RunContext Client.
        DanceBounce reads the venue's music through VenueHeard (its song,
        tempo, first downbeat, shared beat and hype, the same reader each
        client's NPC runner uses). Which venue a client is in is VenueHere's (over the pure
        VenueHereRules: ECLIPSE first, then each Kit.ShowVenues entry with a
        Names.Config, by the box and vestibule its Configuration publishes,
        ReplicatedStorage.ClubLife for ECLIPSE, VenueConfig's for any other);
        ClubThrow asks it too. VenueAt answers from a plan's Zone instead,
        for the STAFF LIGHTS press (ClubLights), since a plan needs nothing
        published and ECLIPSE has no plan Zone, and is the one home of the
        rule for a venue's Configuration name. VenueSets holds a client
        script's per-venue pieces, built on first use, and VenueMusic reads
        a venue's AudioPlayer; DanceHudVenue keeps the venue the DANCE HUD
        shows. A venue's own set runs only while the player is in it;
        ECLIPSE's runs wherever the player is. DjPlan (ModuleScript, pure): the
        gear schedule; DjPlanGrid (ModuleScript, pure): its bar lines,
        on a beat map or a constant tempo from the first downbeat;
        DjGearTimes (ModuleScript, generated by
        studio/anim/build_anims.py): each gear animation's length,
        contact and loop. ClubCues (ModuleScript): reads the cue maps for ClubRig. DanceTempo
        (ModuleScript): every dance's speed and start for the playing
        track's tempo and beat, and the hype speed, shared by ClubDance and
        the players' DancePlay (DanceTempo.heard and steerHeard are the
        beat lock the clients run on the music they hear); DanceBeats (ModuleScript, generated by
        studio/anim/build_anims.py): each animation's period, beats and phase.
        ClubBeat (ModuleScript, pure; tests studio/club/tests/
        clubbeat.luau): the shared beat ("Shared beat", below), one
        Source per venue over the show's beat (Show/Beat over
        Show/TrackData) and its semantic events (Show/Semantic), on the
        server (ClubLifeDeps) and on each client. ClubBeatPlace
        (ModuleScript): the clients' one Source per venue, built once
        from that venue's Configuration, shared by ClubShake,
        DanceBounce, DjGear and the players' DancePlay.
  ReplicatedStorage.ClubLife       Configuration of attributes ClubLife sets:
        one per Kit.ClubLife.Client entry (CueMap_<key> per ECLIPSE track:
        its hand map, else its analysis's cues, CueMaps; CueLead and
        SeekJump among them), ClubMin/ClubMax (the club box,
        vestibule included) and VestibuleMin/VestibuleMax (in the club =
        inside the first, outside the second), PitCenter, PitRadii (the
        pit's half-size with its step, so the shake's full strength covers
        the step ring), Anim_<Name> per animation (the user's uploads),
        and the DJs' DjOnAir, DjMixEnd and DjHandoverAt (ClubLife).
        Tempo_<key> (Kit.ClubLife.TempoAttribute), a Kit.ClubLife.Client
        entry beside its CueMap_<key>, is each ECLIPSE track's BPM
        (Kit.ClubLife.Tempo: its main section's, measured from its
        loudness log's kick period, two decimals; cues.md's Tempo line).
        ShowBeatShake, ShowBeatDjs, ShowBeatDancers and ShowBeatNpcs
        are the shared beat's four switches and ShowBeatEnergyStep and
        ShowBeatMaxLate the clients' Sources' semantic values, all
        Kit.ClubLife.ShowBeat's (also Kit.ShowVenues.eclipse.Beat), each
        switch read at each use, so a flip in Studio switches the server
        and the clients together.
  ServerStorage.DalbitAnims        the KeyframeSequences Rojo maps from
        studio/anim/out (generated by studio/anim/build_anims.py), the
        brief 18 item 16 dances in its Hardstyle folder (the Liquid dance
        as Glowsticks, the name it was uploaded under): the source to
        re-publish an animation; nothing reads them in Play.
  Workspace.DalbitCrowd            the dancers and Hina (outside the
        Building), scaled 1.2x, no name tags. Dancers cycle between the pit
        and any free Seat in ECLIPSE (dance 2-4 min, sit 1-2 min); while
        dancing they drift between free pit spots facing the DJ, solid and
        pushable (3x their material density), shuffling back to their
        spot; pushed off the floor's reach, or not back by DriftTimeout,
        they stop dancing and walk back on the navmesh. Walkers step round
        a player ahead; a blocked walker re-plans; only a truly stuck one
        (no path, or no progress for StuckTime) picks another seat or spot,
        and one stuck on every try is set onto its goal (the last resort,
        the reason warned). A dancer that finds no path to the pit from a
        pocket narrower than the path agent (a stool's side) steps out of
        it once to the nearest place with room (NpcWalk.roomNear) and
        tries again. A walker making progress is never set onto
        anything. The primary DJ (Hina outside the event) rotates the DJ
        loops and reactions at the console; each DJ model carries DjRole
        (Primary, Hype, or Leaving for a B2B DJ on its way out), DjSlot
        (deck, the waiting spot's side 1 or 2, or walking) and DjNext
        (the upcoming B2B DJ).
        The crowd level (brief 42 answer 50): with Kit.ShowVenues
        .eclipse.Crowd.Runner on, ClubLife follows ECLIPSE's Level_eclipse
        on ReplicatedStorage.DalbitShow.VenueCrowd (Kit.ShowCrowd, the
        sky's; unset reads Low). Off sends the fixed cast (the pit's
        Dancers and the VIP floor's) out to the lift front, removed
        unseen; Low is the fixed cast; Night adds Kit.ClubLife.NightShare
        of the EventDancers and Full all of them, in RaveLookData's crowd
        looks, appearing unseen at the lift front and walking to free pit
        spots (a VenueCrowd runner, ClubLifeLevel and ClubLifeExtras), and the
        Life script brings no pit event dancers (Kit.Npc.ClubExtrasRunner).
        Hina and the B2B DJs stay at every level. With Crowd.Runner off
        the fixed cast dances at every level.
  Rave         Kit.ClubLife.RaveShare (a third) of the Dancers slots,
        every night, wear RaveLookData's crowd looks (brief 58 answer 10):
        Clubbers.count of them, spread evenly over the slots that are not
        a clubber's (ClubLifeCast.dancers), each look once, out of the
        upscale looks' share; the clubbers keep theirs. The upscale looks
        make up the women and men the clubbers' and rave rosters leave, so
        the pit keeps the upscale pool's two women to each man. They carry
        no clubber flag. The pit's extras wear
        the same 8 looks, so at Night and Full a rave dancer and an extra
        can wear one look at once.
  Clubbers     the experienced clubbers (brief 18 item 25): dark
        underground looks (ClubberLookData, built by ClubLooks), about
        Kit.ClubLife.ClubberShare (a third) of the crowd, mixed with the
        upscale looks: that share of the Dancers slots (an even spread,
        Clubbers.isClubber; within the cast, not extra; in the dancers'
        part of the looks) and of the house's club-bound parties (Life;
        in the guests' part). They take free pit spots
        among the ClubberBooth share nearest the DJ booth first
        (ClubSpots.nearBooth), never the VIP tiles; the house's clubbers
        stay through the night (to dawn by the sky's own night rule,
        NightCount over Kit.Atmosphere.Night). Each carries npc.clubber, which b1's
        ClubDance weights toward the hard moves. Clubbers (DalbitNpcs,
        pure) holds their rules.
  VIP floor    Kit.ClubLife.VipDancers more dancers (EventLooks' looks)
        dance on the VIP dance inlay all the time and never sit: its
        eight tile centres (CLUB_VIP_DANCE_SPOTS; Kit.ClubLife.VipFloor
        is CLUB_VIP_DANCE), the six in Kit.ClubLife.VipPreferred taken
        first; claimed, drifted between and walked back to as the pit's
        are. During the club event VipEventDancers more come and take
        the free tiles, so the event fills all eight. The aisles round
        the inlay carry the walk to the booths and the stools. During a
        guest set with UNBROKEN visiting, its own members (Life's) stand
        at the VIP rail ("Guest set", below): five rail spots behind the
        rail tables' stools, off the inlay.
  Club event   ServerStorage.DalbitClub: Event (boolean, the staff's event
        mode sets it) and EventDancers (the event-only dancers alive,
        Life's count). While Event is true every dancer and club guest
        dances and none sits (a sitter stands and goes to a spot), and
        Kit.ClubLife.EventDancers (as many as Dancers) extras come by lift through the
        club's door and vestibule as its customers do (Life's event
        parties, in EventLooks' looks). When it turns false the extras
        regroup inside the club's door and leave by lift, removed out of
        sight, and the regulars' cycle resumes.
  ECLIPSE B2B  While Event is true three DJs share the booth (brief 18
        item 14): Hina and the B2B DJs Yena and Riku, who walk in when it
        turns true (the user's route): they appear, unseen, in front of
        the lower service lift's door (a fixed closed door; Life's
        ServiceLift pickup), walk to the club's flush door, through the
        vestibule and across the club on the navmesh to the DJ's front
        and on to the front of the booth's south end (EntrySide), then,
        scripted (the booth is closed to guests), both sidestep facing
        along the booth (a body is wider than the gap) through the
        2-stud gap between the console's south end and the south speaker
        stack (y 157: the west mouth x 222.4, the console's centre 225,
        the east mouth 227.6) to the lane x 232 (behind the monitors and
        the DJs' line), up the lane facing the way it goes to its
        waiting spot's y, and a step forward to the spot facing the
        crowd, either side (B2B.route, B2B.leg). One is in the gap
        at a time: the second holds at the last navmesh point until the
        first has reached the gap's east mouth (B2B.gapBusy). The three stand next
        to each other (the user: ready to take over): the primary at the
        deck (Hina's spot) playing the DJ loops, the other two shoulder
        to shoulder either side at their waiting spots, dancing the
        club's hard and arm moves (ClubDance's Hype draw), reacting to the crowd and playing
        Kit.ClubLife.B2B.DropMove (Jump) on each drop. The next DJ in
        the rotation (DjNext) preps on the free gear before its turn
        (DjGear, below); the third only hypes. The primary hands over
        after each track change once it has mixed the new track in (the
        first phrase mark at or after Kit.ClubLife.Gear.MixPhrases
        phrases from the start, B2B.swapAt), and every second phrase
        after that (B2B.trackHandovers), round-robin (Hina, Yena, Riku:
        nobody primary twice running), a short sidestep: the outgoing DJ
        steps back to the back line, then the incoming one sidesteps to
        the deck while the outgoing one sidesteps along the back line
        into the waiting spot just freed. The next upcoming DJ stands
        beside the player that is free (south by player A, north by
        player B and the laptop; B2B.handoverSlots): on the wrong side it
        trades with the outgoing DJ, sidestepping along the back line
        while the outgoing one goes along the lane. ReplicatedStorage
        .ClubLife carries DjOnAir (A or B, the other at each track
        change, every mode), DjMixEnd (when the last start's mix
        completes) and DjHandoverAt (the next swap; none solo). With
        ShowBeat.Npcs on the phrases are the track's analysis phrases
        (ClubBeat.phrases, the shared beat's phrase starts; B2B.swapOn
        and trackHandoversOn): every start inside the track is a phrase
        boundary but one under half a phrase from its start, a phrase
        the starts' median spacing (NominalBpm's with fewer than two).
        With it off, or no shared beat for the track (warned once), a
        phrase is 32 beats (8 bars of 4/4)
        at the track's tempo: its published Tempo_<key> (every ECLIPSE
        track has one) when there is one, else
        its cue map's median drop spacing folded into 100-200 BPM, else
        NominalBpm (140). Every drop of the map is a phrase boundary,
        the grid running a phrase at a time between drops; with no drops
        it runs from the track's start. The track changes are the drop
        signal's clock's (CueClock). A handover with under a
        phrase of the track left is left to the next mix. When Event
        turns false Hina is primary at once, whatever the rotation (a
        handover under way stops; B2B.primaryFor, B2B.eventOff): Yena
        and Riku turn Leaving (DjRole), the deck's
        holder steps back and sidesteps to the waiting spot Hina leaves
        while she sidesteps to the deck, and the B2B DJs walk the same
        way back out and are removed in front of the
        service lift once no player sees that spot; an event that
        changes while they walk turns them round at the next point of
        the route. The booth's spots are Kit.ClubLife.B2B's, from Plan
        (brief 18 item 54: at the console's edge, x 227.9 = DJ_CLUB's
        back 227 + Kit.ClubLife.Gear.WorkGap 0.9, the torso 0.3 off the
        console; the deck at y 170, waiting spots y +-4.8 on the same
        line; the back line x 230.3; the lane x 232), every DJ at a spot
        facing exactly plan -x. Each spot's body (4.8 by 1.2 at the 1.2
        scale) is on the platform by 4.3, clear of the speaker stacks by
        6.8, the booth monitors by 3.12 (the waiting spots) and 7.92 (the
        deck), and b3's haze machine on the platform (CLUB_HAZE, the
        north gap) by 5.67 (north) to 14.75 (south); walking the lane it
        clears the monitors by 1.12 and the LED wall by 1.3, its turn to
        the spot the LED wall by 1.23; the back line clears the LED wall
        by 4.8 and the lane by 0.5 (Kit.ClubLife.B2B.Clearance, asserted).
        The south booth monitor overhangs the console's end toward the
        gap (clear of the sidestep by 0.12), so the sidestep stays on the
        gap's line to the lane before turning up the booth: the booth is
        unchanged. Outside the event Hina is the DJ alone, but for a
        guest set ("Guest set", below), which also holds the rotation
        while the guest has the booth.
  DJ gear      The DJs use their gear in time with the music (brief 18
        items 52 to 57), in every mode, on each client (DjGear, a
        client Script; its schedule DjPlan, pure, offline tests
        studio/club/tests/djplan.luau): the gear animations
        (Anim_<name>, the names and contact times DjGearTimes', an id of
        0 skipped) play locally at Action3 over the server's DJ loops and
        under ClubShake's hands-up. The deck DJ (DjRole Primary at the
        deck) mixes into the player not on air: a laptop load, the mixer
        cue button, headphones up (Gear.PhonesHold), the jog to the cue,
        a CUE tap, then PLAY with its contact exactly on the ECLIPSE
        player's NextStart, each step scheduled backward from it by the
        steps' lengths and Gear.StepGap, then a jog nudge; after the
        start fader moves and EQ swaps until the mix completes
        (DjMixEnd); a filter twist through each build cue; on each drop
        of the cue map a drop action with its contact on the drop
        (Gear.PeakDrop on a peak, else drawn from Gear.DropWeights by a
        hash of the track and the cue's time, the same on every
        client), ClubShake's hands-up waiting for its end; under all of
        these the idle chain (DjPlan.idle): entries of Gear.Idle drawn
        by weight (club weights on a club track, hyped ones on a hard
        track or in the event, DanceTempo.hyped), never one twice in a
        row, each for whole bars of its beats range, hashed from the
        track and the slot's server time so every client agrees: the
        knob ride (under Gear.RideShare of the time), a filter sweep, a
        headphone check, the free deck's prep (JogFind and CUE on the
        player not on air, never PLAY) and HandsUpWave off the gear (the
        one dance whose hands stay clear of the console here; DjPoint,
        DjWave and DjHandsUp dip into it); once a track near its middle
        a crate dig (DjgLoad) after the mix, before the next and
        Gear.DropClear beats off every drop. With another DJ in the booth
        there is no free-deck prep (the upcoming DJ's) and no dig (its
        side step would reach the north spot). The upcoming DJ preps
        on a control reachable from its side that the deck DJ does not
        hold and that is not on air (south: player A, else the desk
        headphones; north: the laptop, else player B, else its own
        headphone check), hyping round each drop; with nothing free it
        hypes. The gear set is uploaded (Gear.Uploaded's id is non-zero),
        so the deck DJ plays no server DjLoop (B2B.deckLoops): its arms
        are the gear layer's. For each laptop load the north waiting
        DJ steps back to the back line from just before the load until it
        ends (ClubLife's standAside, DjPlan.aside), as the load's side
        step carries the deck DJ into its spot. A one-shot a client reaches late starts that far in, and
        is skipped once past its contact, except the mix's CUE and PLAY,
        never skipped; a drop action is cut at the next mix's CUE, so a
        skip's PLAY lands on time. Every gear animation is preloaded and
        loaded on each DJ's Animator as it appears; a one-shot still
        loading is placed at the shared clock's seconds in once loaded,
        and a new plan (track change, skip, seek) fades out a one-shot it
        no longer has. The loops follow DanceTempo
        for a name DanceBeats has. With ShowBeat.Djs on and a shared
        beat for the track, the idle chain and the crate dig take their
        bars from the track's beat map (DjPlan.idleOn and digOn on
        DjPlanGrid) and the loops play and steer on its beats at its
        bpm (DanceTempo.positionAt, steerAt); the mix and the drop
        actions stay on NextStart and the cue map. Off, or no shared
        beat for the track (warned once), the bars and loops count from
        Tempo_<key> and the cue map's first downbeat.
  DJ speed     The DJs' animations (DjLoops, DjReacts, the
        drop's Jump, a DJ's dances; all three DJs, Hina solo too) play
        by the rule every dancer plays by (DanceTempo, brief 18 item 33):
        the track's tempo on a normal night's club track; while Event is
        true or the playing ECLIPSE track is in the hard set
        (Kit.Sound.Party.Eclipse), one loop in Kit.ClubLife.HardCycle
        track beats (the DJs' own beats). ClubLife's djStart plays a DJ
        loop from DanceTempo.position, on the beat, and
        djSteer sets its rate again every LockTick and phase-locks it
        while hyped; djRate is the rate of the one-shots (the reactions,
        the drop's Jump), played from their start. With ShowBeat.Djs on
        and a shared beat for the track, djStart and djSteer run on its
        beats at its bpm (DanceTempo.positionAt, steerAt); off, on
        Tempo_<key> and the cue map's first downbeat. ClubDance plays and
        locks a DJ's dances (on ShowBeat.Dancers' grid, "Dance draw").
        An animation DanceBeats lacks (the lounge's
        Drink and Toast) plays at 1, unlocked.
  Early DJs    Before an auto event night (brief 18 item 24), each B2B
        DJ comes in early with Kit.ClubLife.B2B.EarlyChance (0.4), at a
        time drawn once a night inside EarlyHours (1 to 3 in-game hours)
        before its dusk (EarlyDjs, pure; tests studio/club/tests/
        early.luau), by the same service-lift route, and lounges on a
        free VIP dance tile (claimed in Claims, a standing spot no
        player sits on), playing Drink or Toast now and then; it takes
        a tile only while the inlay holds under Kit.ClubLife.VipMax (6,
        the user's 4 to 6 outside events: VIP dancers plus lounging
        DJs; EarlyDjs.mayLounge), else it waits in the vestibule. When
        the event starts it walks from there to the booth. The countdown is
        b2's NightCount.untilEvent (ReplicatedStorage.DalbitSky) on
        SkySync's NightCount, HoldAt and CycleStart; missing (no auto
        event nights in the place), early arrivals are off. A staff
        event can't be foreseen: both walk in. A dark event night with
        no auto event running (SkySync EventLocked false) sends an early
        DJ home.
  Guest set    A visiting DJ plays a guest set (6b2, decisions 56 and
        72; brief 23 answer 8) with its own body, one body per star
        (6b2 interfaces 15): HEXA, on a celebrity visit, plays
        Kit.Celeb.Stars.hexa.guestSet.tracks (2) tracks. Once its
        party stays in its ECLIPSE leg, the celebrity runtime
        (DalbitCeleb's CelebRuntime, through Celeb's adapter, a no-op
        where DalbitClub is absent) has Life walk HEXA on the navmesh
        to the hand-over point (Kit.ClubLife.GuestSet.Front: the B2B
        route's last navmesh point at the DJ front, x 218.5) and lend
        its body to the club there (GuestSet.start(body, starKey,
        opts)); Life then leaves the body alone and holds its party's
        stay. ClubLife takes it on in Workspace.DalbitCrowd (so DjGear
        sees it) through the scripted gap legs to a free waiting spot.
        In the event the booth's three spots are full: it takes the
        spot of the next B2B DJ due (GuestSet.replaced: never Hina,
        never the deck's holder), who walks out for the set and back
        in after it; a B2B DJ due in while the guest has the booth
        (the event starting mid-set) stays out the same way, so the
        booth never holds a fourth. On its spot the guest takes the
        deck at once (a handover; Hina hypes on a waiting spot) and
        the rotation holds (DjHandoverAt none); it mixes in two new
        tracks (its own CueClock's track changes) and hands back at
        the second one's swap (B2B.swapAt, GuestSet.handBack): to Hina
        outside the event, to the next in the rotation in it.
        B2B.primaryFor, upcoming and eventOff take the guest's index:
        it is primary at the deck, event or not (outside the event
        Hina is primary every tick but then); the event ending mid-set
        leaves it the deck. Then it walks back out to the hand-over
        point and is given back (unanchored, its DJ attributes
        cleared, back in Life's folder; GuestSet.showing(starKey)
        false), and ServerStorage.DalbitClub.GuestSetEnded
        (Kit.ClubLife.GuestSet.Ended, a BindableEvent) fires (starKey,
        played); HEXA rejoins its party's dancing, or its leave. Sent
        home mid-set (GuestSet.stop), the deck is handed back at once
        and the body walks out to the hand-over point and leaves with
        its party. With UNBROKEN visiting (Kit.Celeb's guestSet.rail)
        and its party staying at its table or in the club, Life walks
        its members on the navmesh, while the club has HEXA, to
        claimed rail spots (Kit.ClubLife.GuestSet.Rail, Claims
        "eclipse:Rail:<i>", Kit.Celeb.GuestSet): one between each pair of the
        rail tables' stools, a body's room behind their approaches (y
        116.4; x 170, 174, 178, 182 and 200.5), facing the deck,
        playing FanCheer or StarWave (RailMoves) every LoungeGap
        seconds; they walk back to their party when the set ends.
        ClubLife spawns no body for a visiting star.
  Drop signal  ServerStorage.DalbitClub.Drop (Kit.ClubLife.DropSignal), a
        BindableEvent only ClubLife fires: once per cue entry of the
        playing ECLIPSE track's map as its time passes, with { track,
        kind (drop, break, build or burst), time, peak (a drop's "peak"
        flag, "76.10 drop peak") }. CueClock (ModuleScript, pure; tests
        studio/club/tests/cueclock.luau) steps it each Tick at the
        ECLIPSE player's place in its track (GetServerTimeNow() -
        TrackStart, or PausedAt); a track change or a seek resets it. A
        track with an empty map fires nothing. That is its source with
        ShowBeat.Npcs off, or with no shared beat for the track (warned
        once). With it on, the signal fires once for each peak event (a
        drop cue) a ClubBeat follower crosses on the shared beat, with {
        track, kind drop, time, peak (ClubBeat.isMajor: its cue's peak
        flag) }, and no break, build or burst entries; a join, seek or
        new track replays none ("Shared beat", below). The track changes
        stay CueClock's either way. The hype DJs' drop move and
        ClubDance listen to it.
  Dance draw   ClubDance (ServerScriptService.DalbitClub, brief 18 item 16)
        picks every move the pit's and the VIP floor's dancers and the hype
        DJs play, through ClubLife's play, stint, rest and held. The moves
        are Kit.ClubLife.Moves in three sets: Hard (Hakken, Jumpstyle,
        RunningMan, TStep, Stomp, FistPump, Shuffle, Jump), Club (Jacking,
        CuttingShapes, BerlinSway, Bounce, TwoStep, ArmSway, Spin) and Arms
        (HandsUpWave, Liquid, the arm wave uploaded as Glowsticks);
        JumpstyleMirror is the pair's partner half only. A set is drawn by
        Kit.ClubLife.Mix for the kind of track (a key of Kit.Sound.Party's
        ECLIPSE list is Hard, any other Club): 70% the track's own set, 20%
        Arms, 10% the other, then a move of the set, a dancer's favourites
        (FavouriteCount per set) at FavouriteShare. For DropBoost phrases
        after a drop on a hard track or in the event the hard share rises by
        DropLift and every free dancer draws again; a club track's drop on a
        normal night lifts nothing. Every move plays at DanceTempo.rate for
        the track's Tempo_<key>: the track's tempo on a normal night's club
        track; on a hard track or in the event (DanceTempo.hyped) one loop
        in Kit.ClubLife.HardCycle track beats, double time for Hakken,
        RunningMan, Shuffle, Stomp and FistPump, whole-beat for the rest,
        within MaxRate. It starts from DanceTempo.position, so its beat 0
        lands on the track's grid counted from the cue map's first cue (a
        bar's downbeat for a loop of 4 beats or more), and every LockTick
        ClubDance's lock sets its rate again and, while hyped, nudges its
        speed back onto the beat (DanceTempo.steer, within LockClamp). While
        the venue the player is in is hyped (outside them all, ECLIPSE) each
        client's DanceBounce (ReplicatedStorage.DalbitClub) dips every
        dancer's root in that venue on each beat (DanceTempo.dip; none for an
        airborne move, for the DJs' deck loops DjDecks and DjHeadphone,
        Kit.ClubLife.BounceSkip, so their hands stay on the decks, or with
        reduce motion on). With ShowBeat.Dancers on and a shared beat for
        the track, DanceTempo's beat grid is the shared beat's (its
        downbeats, beats counted from the first): the crowd's moves and
        hype DJs' dances (ClubDance, DanceTempo.positionAt and steerAt at
        the Track's bpm), the bounce (DanceTempo.dipAt) and the players'
        DancePlay all run on it, so a tempo that drifts moves them with
        it; a client's grid waits for its spawned setup, the cue map's
        grid till then. Off, or no shared beat for the track (warned
        once), the grid is Tempo_<key> from the cue map's first cue.
        The server plays and steers no dance:
        each start is a record on the dancer's Act slot (a Music record, its
        start in song seconds, with the song's track), which each client's
        NpcAnimPlayer holds until that client's clock reaches the record's
        track, then plays at the song's seconds as that client hears them and
        keeps on the beat (DanceTempo.heard, steerHeard). A pair's move starts on its first loop at or after
        Kit.ClubLife.PairTurn (the turn to face each other), its time
        held that long.
        Crowd moments: on a peak (the drop signal's peak flag),
        in the event always, else at Kit.ClubLife.MomentChance, every free
        clubber and MomentShare of the other free dancers play the track
        kind's Moment move (Jump on a hard track, HandsUpWave on a club one)
        together for MomentBeats, each starting its own lag after the
        beat (ClubDance.lag: Kit.ClubLife.MomentLag's lognormal, median
        50 ms, 5-95% about 28-89 ms, capped at 180 ms, never early, seeded
        from the drop and the dancer; the lock holds it there; the hype
        DJs' drop Jump starts by it too), then return to their moves. Pairs: at
        PairRate a minute (more in the event) two free dancers standing
        PairRange apart face each other and play Jumpstyle and its mirror
        from one start for PairBeats; a drift or a push ends it. Glowsticks
        (ClubDance.sticks) are gear: as a stint starts a crowd dancer picks a
        Neon UvViolet stick up for each hand at StickShare (more in the
        event) and keeps them till it ends; when the event mode changes
        mid-stint the next tick draws again (ClubDance.stickSwitch), so the
        stints running take the new mode's share at once; one small
        shadowless PointLight a dancer, in the right-hand stick; never a hype
        DJ. An experienced
        clubber (npc.clubber, set by ClubLife's spawn) weighs the hard set
        ClubberHard times as much, always joins a moment and carries sticks
        StickClubber times as often. ClubDance never times a cue map: it
        hears the Drop signal. DECISIONS 16-1 to 16-17.
  Glowstick throw   (b4 features item 6, any show venue) ClubThrow
        (ServerScriptService.DalbitClub; values ClubThrowConfig, pure
        rules ClubThrowRules, names ReplicatedStorage.DalbitClub's
        ClubThrowNames; offline tests studio/club/tests/clubthrow.luau)
        owns the thrown sticks. A player with GLOWSTICKS on in a show
        venue (VenueHere.at: its box less its vestibule; a venue not
        published holds nobody) presses THROW in the DANCE
        panel; the client sends the camera's look through the Sticks
        remote (Kit.Emotes.RemoteSticks, the player system's, which checks
        the verb, the aim and the player) to ClubThrow.throw, which refuses
        outside every show venue or within Gap of that player's last throw.
        The OverarmThrow animation plays on the thrower's Animator and the
        stick leaves the right hand at its Release marker (ReleaseTime
        without one); while AnimId is 0 (not uploaded) it leaves at once.
        The stick is a ClubStick (the held sticks' Neon stick and light),
        loose and collidable, server-owned, launched along the aim with an
        upward Arc; it lands, lies loose (kickable, no pickup), glows Glow,
        then fades over FadeTime and is gone. At most MaxOnFloor
        glow at once, the oldest fading first. They lie in
        Workspace.ClubFloorSticks (ClubThrowNames.Inst.Floor), whose
        ThrowGap attribute the DANCE panel's cooldown reads, and StickColor
        gives them the wash like every stick. On a peak drop NpcThrows of the
        pit's dancers holding sticks throw one each toward the pit's centre,
        within NpcSpread either way (ClubLifeDancer.throwOnDrop).
        ClubThrowFlight (studio/club/client, pure) holds the flight and floor
        values (Speed, Arc, Spin, HandOffset, Glow, FadeTime, MaxOnFloor,
        AnimId, ReleaseTime) and the rules both throws read: overflow (how
        many sticks on the floor must fade, oldest first, to keep the cap)
        and velocity (Speed along the aim plus Arc straight up). An NPC's
        throw is client-only: ClubThrow writes ClubThrowNames.Attr.Throw (the server time and the aim) on
        the model and publishes the throw animation as a Shot record, and
        each client's ClubNpcSticks releases a clone of the thrower's held
        stick at the Release marker of its own track, or at the stamp plus
        ReleaseTime on its ListenerClock if no marker comes. These sticks
        lie in Workspace.ClubFloorSticks on that client alone, in a
        per-client pool capped at MaxOnFloor (ClubStickFloor), apart from
        the players' shared sticks.
  Player dancing   DanceHud (brief 18 item 34: every dance lives there)
        plays the picked dance on the player's own character (it
        replicates); walking and jumping keep it playing. Every chip
        toggles: tapping the playing dance (or RANDOM) stops it, and so do
        sitting, dying or respawning. Its disc DANCE (the shared EdgeDisc:
        the note icon, a violet ring while lit: its panel open, a dance
        playing or glowsticks on) shows everywhere, at
        its place among the edge discs (Kit.ClubLife.Client.EdgeName in
        Kit.Display.EdgeButtons, always present, placed by EdgeSlot,
        section 29), the panel opening to its left with no close button
        (the disc toggles it, one edge panel open at a time). The panel is
        an ink panel 400 wide (Kit.ClubLife.Client.PanelWidth, ECLIPSE's
        matte black with a faint edge line), drawn to the HUD spec's dance
        panel (brief 36 panel 05) from the shared HUD components
        (HudTracks, HudChips, HudInputs, HudLines, HudIcons in
        ReplicatedStorage.DalbitPlayer; docs/detail-notes/36/
        hud-components.md), violet as their accent. Its head stays put: the
        tab track CLUB,
        HARD and MORE (Kit.Emotes.DanceTabs: CLUB Jacking, Cutting shapes,
        Berlin sway, Liquid; HARD Hakken, Jumpstyle, Jumpstyle pair,
        Running man, T-step, Stomp; MORE the original eight and Roblox's
        three default dances, Classic 1 to 3), the open tab a solid violet
        fill; a row with RANDOM at the left (a row action: random dances,
        changing as often as the NPCs do) and the GLOWSTICKS switch at the
        right; in a show venue with glowsticks on, THROW across the row under it
        (the glowstick throw, unavailable for the throw gap after a press);
        SPEED with its readout in X ("1X", "1.5X"), its rail labelled 0.5X,
        1X, 1.5X and 2X and notched only at the stops (in a show venue the
        move's on-beat steps, where a drag snaps; smooth outside); in
        a show venue only, SHAKE under SPEED, its readout a whole percent of
        the tuned shake ("40%", 0% to 200%) and no rail labels, as the
        spec draws it (the player attribute ClubShakeScale, which scales
        the camera shake); then a
        rule. Under it the open tab's dances sit in a two-column grid, and
        only the grid scrolls when the screen is short. The shop's six
        dances come after their tab's own, Tutting, Waacking, Heel turn and
        Steel stomp on CLUB, Shuffle kick and Hardstyle kick on HARD
        (section 30's "Shop dances and emotes"): one the player doesn't
        own spans both columns on a row of its own after the tab's single
        chips, with its name, a lock and its price, unavailable in look; a
        tap on it opens the MOON panel's SHOP at that dance (its chip stays
        pressable, ProfileState.openShop). In a show venue (DanceHudVenue,
        from VenueHere.at; each venue's Names.InVenue LocalPlayer attribute
        is true inside it alone, ECLIPSE's InEclipse,
        Kit.ClubLife.Client.InClubAttribute) the dances follow that venue's
        music, and while the disc is lit with the venue's rig streamed in it
        breathes with that rig's Swell like the halo's glow (its violet ring from the halo's
        GlowMin to full; EdgeDisc.level). The
        player's own JOIN prompt for the pair is marked PromptOff
        (HudNames.Attr) as it arrives, so the house prompt look leaves it
        undrawn. The dances play as section 15's
        "Players' dances" says; every word goes through HudText, in
        ECLIPSE's own colours with the violet accent for the active state
        only.
  Rig signal   ClubRig sets client-local attributes on the Rig model: Swell
        (0..1), Beat (0..1 bass envelope), Burst (boolean) and Drop (+1 per
        drop); DanceHud reads Swell for the DANCE disc's breath (any other
        venue's rig has no ClubRig: RigStadium writes its Swell from
        the frame's energy), and in ECLIPSE ClubShake reads them while ShowBeat.Shake is off or the shared
        beat gives it no signal (no source, no song position, no Track
        for the key, each warned once, or no AudioPlayer streamed in).
        With it on and a playing track, the shake's pulse is the grid
        beat's envelope (ShakeMath.gridBeat over the seconds since the
        last grid beat, BeatDecay's shape, as ClubRig's Beat), its swell
        the semantic stream's energy (ClubBeat.state), and its jolt and
        the primary DJ's drop hands-up come on each peak event (a drop
        cue) a ClubBeat follower crosses, so a join or seek replays
        none; that signal needs no Rig. Any other venue has only that
        signal: with its switch off or no grid it has no shake, warned once.
        The shake runs in the venue the player is in (VenueHere.at, not a
        vestibule), strongest in the pit; on a venue's peak its primary DJ
        plays the hands-up (DjHandsUp, in the stadium the headliner while it
        stands at a counter).
  Shared beat  ClubBeat (ReplicatedStorage.DalbitClub, brief 41 item 20;
        docs/detail-notes/show-control/b4-consumers-contract.md) gives
        the club's consumers the show's beat (Show/Beat over
        Show/TrackData) and its semantic events (Show/Semantic): one
        Source per venue on the server (ClubLifeDeps) and one on each
        client (ClubBeatPlace). A track's bpm is Kit.ClubLife.Tempo's,
        else its beat map's mean. Its follower fires each event at most
        once and no later than MaxLate: a first step or new track within
        SeekJump of the track's start fires the events up to there, as
        CueClock does; a join further in, a seek, a nil track or paused
        music fires none. A switch off hands its consumer back to its
        own timing (ReplicatedStorage.ClubLife's ShowBeat* attributes):
          ShowBeatShake off: the shake and hands-up on the Rig's signal.
          ShowBeatDjs off: the DJs' loops and gear bars on Tempo_<key>
            from the cue map's first downbeat.
          ShowBeatDancers off: the crowd, the bounce and the players'
            dances on Tempo_<key> from the cue map's first cue.
          ShowBeatNpcs off: the drop signal from CueClock over the cue
            map, the B2B phrases from its drops and the track's tempo.
  Values       Kit.ClubLife holds every tunable (animation ids, timings,
        physics, shake, slider range) with its reason; geometry comes from
        Plan. NPC animation is played on the server except a venue's
        primary DJ's drop hands-up (client-side, ClubShake's DjHandsUp).

HOUSE LIFE (phase 6a)
The house's customers and staff (docs/detail-notes/6a): runtime scripts,
like ECLIPSE LIFE's, not building geometry.
  ServerScriptService.DalbitNpcs   Life (Script): every ControlTick, the
        arrivals and early leavers (Population), the tables (SeatGroups,
        Seating), each party (Machine), the servers and the host (Staff,
        Service), visits, walla and doors; HouseRules holds its pure
        rules. Life is the wiring only (6b3-L): the house lives in
        strict ModuleScripts beside it, one per part, each calling only
        those below it: LifeNames (every name), LifeDeps (the modules,
        required once), LifeState (the one shared state), LifeGeo,
        LifeSetup (folders, crowd level, club event), LifeLinks (the
        other systems, found on first use), LifeBuilding, LifePlaces,
        LifeBodies, LifeWalk (doors and walking), LifeClub,
        LifeParties, LifeCelebParty (a visit's party), LifeWalkers,
        LifeFood, LifeArrive, LifeSeek, LifeLeave, LifePartyStep,
        LifeWarm, LifeStaff, LifeHost, LifeVisits and LifeController
        (the pass and the teardown). HouseLooks (ModuleScript): the
        customers' pool (56
        polished evening looks, no sneakers or daytime pieces: the house's
        parties go on to ECLIPSE too) and the staff's uniforms, NpcLooks'
        shape; a missing look is built plain. Clubber parties
        (Kit.Npc.ClubberShare of the club-bound parties, Population) come
        for ECLIPSE alone in the clubbers' looks and, at night, stay till
        dawn on the sky's clock (SkySync), then leave as any club party;
        a guest of a party whose itinerary starts at UMBRA wears a
        clubber look at Kit.Npc.ClubberUmbra.chance (UMBRA's few; Kit
        derives it from ClubberUmbra.design and the itinerary weights, so
        they number as on every route through UMBRA).
        Clubbers skip dinner: no clubber look is worn at HWA.
        SeatPrompts (Script, phase 5q): sit on any seat (below).
        HostDesk (ModuleScript, brief 29) with its pure rules HostRules,
        started by HostDeskRun (Script): party seating, JOIN MY TABLE
        and private-room booking (Host desk, below).
  ServerScriptService.DalbitLifts  Lifts (ModuleScript): the lifts' one
        contract (arrive and depart, their tickets; floors "151" main,
        "150" lower, "G" the street). The parties ride the real cars
        (section 22): from G up to their floor, and down to G.
  ReplicatedStorage.DalbitNpcs     HouseClient: the staff's chat bubbles.
        Crowd (Configuration, made by Life when missing): Level, "Low",
        "Normal" (the default) or "Busy", written by servers only (the
        staff's Crowd verb and event mode); an unknown value reads as
        Normal. Kit.Npc.CrowdScale (Low 0.5, Busy 1.4) multiplies the
        customer ceiling and its floor; the seat reserve holds at every
        level. A rise brings arrivals at the usual gap; a drop only
        stops arrivals until the house has thinned, nobody sent home.
  ReplicatedStorage.DalbitHouse    Configuration: Kit.Npc.Client (the
        host's line) and the RemoteEvent HostLine (every staff
        chat bubble: the host's greeting, and every line said through
        DalbitNpcs.StaffSpeech from StaffLines' table, rate-limited
        per speaker and per floor by Kit.Npc.Speech).
        HostLine also carries a server-time stamp (StaffSpeech.send and
        say), and HouseClient shows the bubble when its
        ListenerClock.now() reaches it.
  Workspace.DalbitHouse            the customers and the roster's 27
        staff (the sky car bay's host and bartender only where the bay's
        posts are built), scaled
        1.2x, no name tags, each tagged DalbitNpc (5d's footsteps). Up to
        47 customers, one fewer per player, at least 16; parties of 1-6
        come and go by lift and take a whole table, keeping tables free
        for players. Now and then (Kit.Npc.SkyCar ArriveShare and
        LeaveShare, about one in five) a party comes or goes by sky car
        instead (brief 68 (b); LifeSkyCar, SkyCarPartyRules): an arriving
        HWA party is made at the park's door point on SKY GATE's park
        staff site (inside the guard nearest the Sky Garden's bay, its
        walks Kit.Npc.SkyCar.KeepOut clear of the tea attendant's route),
        walks to the car's board points, flies to MOONLIGHT's bay, steps
        out at the exit points and walks to the bay desk's greeting
        spot, where the bay host bows; a leaving party on the main floor
        walks to the bay instead of the lift hall, flies out and is
        removed at the park's door point. While both bays are built and a
        car is free; players come first (no car booked, the lift). A car
        not leaving within BoardLimit (or refused) sends the party to the
        lift; past RideLimit the trip is finished and the guests go on
        from the far bay; an arriving car party's deadline is
        Kit.Npc.SkyCar.ArriveLimit. A party picks its table on arrival in its venue;
        one whose table is taken while it walks there (a player sits at
        it, or reserves it) picks another free table, or moves on when
        none is free (brief 29 answer 7). The host bows to HWA parties and to players leaving
        the main lift core, with "어서 오세요" over "Welcome to MOONLIGHT";
        the sky car bay's host (Kit.Npc.Staff SkyCarHost, the host's look)
        bows to the car's parties at its post. Each sky car bay posts one
        host and one bartender at the Attachments tagged
        Kit.SkyCar.Names.PostTag with their Bay and Role (another bay's
        wearing the same uniforms); the bartender of bay
        Kit.SkyCar.Bar.Bay (SkyCarBartender) works the bay bar's lane,
        Bar:SkyBar, and CHECK and tidying at SkyBar. With no post, nobody
        is posted there.
        Servers take orders and bills on a tablet, carry trays from the
        kitchen pass or the lower service lift, and visit a player who
        sits at a free table. Club guests dance and sit among the dancers.
        Cooks, bartenders, the hall DJ and ECLIPSE's door staff keep
        their posts. The terrace drinks cart's bartender (phase 6b2,
        decisions 44, 68; Kit.Npc.Staff CartBartender, look CartBar: HWA
        front of house's black knit and trousers under a short charcoal
        apron, a white towel over the left shoulder and a white
        headband, Garments ShortApron, Towel and Headband) stands behind
        the cart (post Cart: Plan.CART_BAR_POST, CART_BAR_STAND off the
        counter's east side, plan (188.9, 41), facing west) pouring, ladling and wiping
        (Work.Cart: CartPour, CartLadle, CartWipe, never the same twice
        running), and works the cart's bar lane, Bar:Cart (6b2
        interfaces item 17): the drinks ordered at the cart's places
        (menu place Cart) are made at the cart and carried from its
        pickup (Plan.CART_BAR_PICKUP: the work strip's north end, half
        an aisle out, plan (189.5, 49)) to the seat each came from. The
        cart's places, each its own table on the one menu (brief 23
        answer 11; Kit.Cart): Cart_1 "DRINKS CART", its two stools,
        with the tablet; Cart_Garden "WIND PORTAL", the wind portal's
        loungers (Portal.Garden, Lounger_ models, not the benches), and
        Cart_Lounge "HALL LOUNGE", the hall lounge (Main.Lounge), each
        a tablet place with no tablet (Tablet false: its seats' MENU
        prompts are the way in), its Attachment on a seat at the
        group's centre on the floor. Build.placeSeats names all their
        seats and builds the two without a tablet. A cart order whose items the
        bar does not make goes the kitchen's way, which needs a server
        covering the seat's table: none covers these seats, so such an
        order is refused. Kit.Npc.Errands.CartDrinks (a tray walked to
        a random seat of Serves, not tied to an order) is off. The
        cart's stools take no NPC party (Kit.Npc.Unseated). Walks into or out of UMBRA and ECLIPSE hold their
        swing doors open (HoldOpen); a walk gives up only when truly
        stuck (no path, tried again at gaps doubling from BlockedTime,
        or no progress, for StuckTime; one that finds no path from a
        pocket narrower than the path agent, a chair's end against a
        rail, first steps out of it once), and one to a standing place
        that gave up ends with one reset onto it, the reason warned
        with the walk's purpose and plan x and y. A walker already at
        its goal has arrived without a plan. The servers' stations
        stand where the path agent has room, clear of each other and of
        the pickups, spread along their strip at least the agent's room
        apart where it is long enough; a station left on its slot
        unchecked is warned. A guest
        whose body is lost (a reset that did not take, a dancer whose
        walk back gives up again soon after a reset, a body off every
        floor) is removed. A leaving party gathers in the lift hall on
        waiting spots by one lift door (HouseRules.lobbySpots, from the
        hall's built geometry in every lift hall: each door flanked by
        two spots Kit.Npc.Waiting.Back off its wall (a bench's depth
        plus Clear on a wall with benches) on its opening's jamb
        lines, facing the opening's middle, the riders' lane between them
        the opening less a body; a jamb whose body would stand in front
        of a call panel or the directory board moves just clear toward
        the middle; a spot within Clear of a hall piece or an end wall is
        left out, its door keeping the other; one row per door, no
        second row; never two guests on one spot, and a guest with no
        free spot stands where it is, warned;
        Kit.Npc.Waiting.Trace on the stats folder prints them) and calls
        a lift only once
        everyone is there; once its call has a car (Lifts.assignedCar) it
        moves to the spots by that car's door. Each guest steps to a spot in
        the car clear of anyone already inside, never set onto it. The
        doors wait on that step Kit.Lifts.BoardHold at most, and a
        rider's floor or close request ends the wait at once; then they
        close with whoever is aboard and the rest take the next car. Club
        guests walk back to their spot as the dancers do, at most once
        every BlockedTime. Looks repeat
        past their pools: a guest takes the least-worn look, one not worn
        in its party's first venue when it can; staff past a uniform's
        looks wear one from another post or floor; the dancers keep the
        women-to-men share of their looks.
  Manners  (brief 24 items 3-5 and 7; NpcWalk, NpcManners, NpcFormation,
        Kit.Npc.Manners) every walk with Kit.Npc's cfg (the house, staff
        and the street) keeps right of the way's centre, about
        WallBuffer off walls and furniture (shrunk to what the way
        leaves), and gives way: round still bodies (seated, or the
        BusyAttribute), slowing behind slower walkers, stepping right for
        oncoming ones, and aside for a tray carrier (CarryAttribute),
        which never slows. The free width comes from two swept columns
        across the heading (table tops and the hall's vase plinths
        count); a target off the path is taken only with a body's Room
        and a clear way at Low (a table top's middle), else the plain
        path. A walker moves on to the next waypoint only in sight of
        it (the stair's glass guards); a path through a pocket narrower
        than a body (the strip behind the hall's vase plinths) is planned
        again with a wider agent, and a re-plan that finds no path first
        steps back onto the last waypoint passed. While MannersOff_street
        (Kit.Streets.MannersOff) is true on the stats folder, the street
        walks as before brief 24 (an A/B switch, off by default). Inside the crowd zones (ECLIPSE,
        the lift lobbies, the lower floor's bars) only bodies are kept
        apart. A party walks in formation behind its first member (2
        side by side, 3 abreast, pairs, staggered rows), narrowing to a
        stagger and single file in narrow ways; a member whose way to
        its slot is blocked, or that stops moving, walks its own path.
        Exact moves (boarding a car, the street's crossing lanes and
        curb spots) walk without manners.
  Walla    WallaLevel (0..1) on Building.Sound.Sound_Dining, Sound_Hwa and
        Sound_Umbra from each zone's seated count, for 5d's beds.
  Values   Kit.Npc (every tunable, the roster, the errands, the animation ids) and
        Kit.Lifts (the floors, slide time, open and board holds, spots);
        posts and lift doors from Plan.
  Sit on any seat (phase 5q)   Walk onto a free seat on desktop and
        laptop. The Sit prompt, its press action and its shortcut are
        available only on mobile. Keep menu, grill, bill and lift
        prompts independent of seat acquisition.
        SeatOffers treats a touchscreen with both keyboard and
        mouse as a laptop. TowerSeats checks the original GUST and
        SkyGate caps and lifts only the covered invisible seat pads
        at runtime. The visible stone and timber stay in place.
        SeatPrompts puts a "Sit" ProximityPrompt
        (SitPrompt, the house look of section 29, a press) in every Seat of the
        Building, the ground district and the Seoul development
        (Kit.Seats.Roots; 650 and 78 seats by the last counts for the
        first two; a root not built in a place is skipped
        until it appears), at runtime only, so the
        snapshots are unchanged. A prompt shows only while its seat is free:
        no Occupant, not Disabled, not reserved in Claims (an NPC party's
        table, a dancer's seat; a player hold, a table the host desk holds
        for players, leaves it shown), and has a clear line of sight (the prompt
        sits on an Attachment PromptHeight above the seat, so its own
        furniture does not block it; a seat behind a wall shows none). A press is checked again on the server
        (free, within Distance + Reach, and a ray from the player to the
        prompt's point passing only bodies and the seat's furniture) and sits the player there; a
        player already seated is refused (stand up first). While the
        local player is seated (any Seat or VehicleSeat), no sit prompt
        shows for them (brief 28): ReplicatedStorage.DalbitNpcs.SeatClient
        finds the prompts by their tag (Kit.Seats.Name, published on that
        folder's SitPromptName attribute) and zeroes their
        MaxActivationDistance on that client only, putting it back as
        they stand on mobile. A booth seat closed by the glass is
        sat at its bench's open end and slid along with the NPCs'
        NpcWalk.slide when the way is clear, else sat directly (a seat
        whose bench lookup fails is warned about once and sat directly). A
        seat whose prompt point is within CallClear (the lift call
        prompt's Kit.Lifts.CallDistance) of a lift call panel (tagged
        Kit.Lifts.CallTag, panels built later included) shows no prompt and
        refuses a press, so E there always calls the lift. The player
        is then a seated player for Life (visits, evictions) like any
        other. New Buildings and swapped roots get prompts within a Tick;
        the script's Seats attribute counts them. Values in Kit.Seats.
  Celebrity visits (phase 6b2, docs/detail-notes/6b-design.md 47-58,
        62-65, 69-74)   ServerScriptService.DalbitCeleb: Celeb (ModuleScript,
        the one runtime: the visits in and waiting, the STAFF VISIT row's
        Celeb.visit and Celeb.sendHome, the session's photocards
        Celeb.grant and Celeb.hold, the stars' prompts Celeb.interact),
        CelebPass (Script: each Kit.Celeb.Tick the night's quiet visits,
        once or twice a night at random on the sky's NightCount, the
        meetings' toasts and the prompts, and the acts in published as
        ReplicatedStorage.DalbitCeleb.State's Visiting for the STAFF
        chips), CelebRules (pure rules), CelebRuntime, CelebLookData,
        CelebCard (the photocards), CelebHeld (the card in the hand),
        CelebGrip (where the card sits against the hand) and CelebPrompts.
        ServerStorage.DalbitCeleb: CardGranted and ToastedWith
        (BindableEvents, (player, starId)).
        Life brings a waiting visit in as a party of fixed people: a star
        (or UNBROKEN's members, or an anonymous VIP) with 2-4 black-suited
        bodyguards, a manager and a stylist; it counts toward the ceiling,
        is never a leaver, and the house thins (the party furthest into
        its stay pays and goes) to make room. A star sits only at a lower
        private room or a terrace grill, never a table kept for players.
        The whole UNBROKEN (5 members, 4 guards, 2 managers, a stylist)
        seats its members and managers at a private room's two tables
        together (north room 4, west rooms 3 and 4: 8 seats; Seating's
        room pairs, Kit.Npc.PrivateRooms) or at a terrace grill (6 seats),
        the rest standing. The bodyguards walk on a diamond round the
        leader and stand at the table's ends and sides facing out, and
        step playfully into a nearing player's way (half a body, GuardScan,
        two seconds, back; never nearer than a body's room: Kit.Celeb
        .Sidestep); the stars wave at the host desk; an ECLIPSE leg always
        lands while the club has room anywhere: the dancers on the VIP
        dance inlay's free tiles, the bodyguards and the dancers left on
        the VIP ledge's standing places beside it (a column each side,
        clear of the tiles, the rail spots and the aisles: Kit.Celeb
        .ClubStands), whoever is left in the pit (HouseRules.clubRoom);
        with too few even there the party moves on, warned. A minute
        after the star leaves its lift its 2-4
        fans (UNBROKEN's with signal-red lightsticks) and a photographer
        come up the main lift, outside the ceiling, and wait on the main
        lift lobby's gathering spots and beside the host desk till the
        star leaves. Two stars in: one walking past the other's table
        toasts with it (builder2's Toast when there, at that table's
        GrillKey), the players seated there or at the next table joining
        (ToastedWith). HEXA's ECLIPSE leg brings his guest set with his
        own body ("Guest set" under ECLIPSE): the runtime walks him to
        the DJ front and lends him to the club (Life's handle: inClub,
        away, lend, back; no prompts on him meanwhile, his party's stay
        held), and walks UNBROKEN's members in the house to the VIP rail
        and back; each star is one body.
        CHEF ODA RYU in the kitchen (74): on half his visits
        (kitchenChance, wherever he sits), once his party has sat 30 s at
        its table, he gets up and walks on the navmesh to the kitchen's
        door in the passage (from a lower private room up the monolithic
        stair: NPCs cross floors at agent radius 5 or less, section 19),
        his bodyguards following and holding either side of it along the
        kitchen's east wall; in through the door to nod at the line (6a's
        Bow at half weight) from the east aisle, then to the pass's
        kitchen side in the east aisle (clear of the pass cook and the
        door's parked leaf). There each CelebPass tick he claims his
        table's oldest Ready plate (builder2's Kitchen.claimPlate on
        FoodBus.kitchen, taker Chef:oda_ryu; the ticket shows CHEF'S
        PLATE) for up to 60 s: with one he plates it (6a's Cook) for the
        ticket's plate seconds and finishes it (Service.finish; the tray
        goes out as any plate), with none he nods; then out by the door
        and back to his seat the same way, his guards to their table
        posts. His party
        moving on or leaving, the visit sent home or his body gone ends
        it where it is, a claimed plate given back (Kitchen.unclaim); a
        walk that does not get there sends him back to his seat. Life's
        handle walks him (away, arrived, back). Values in Kit.Celeb
        .Kitchen (the stand points from Plan's KITCHEN, KITCHEN_DOOR,
        KITCHEN_ISLAND, KITCHEN_PASS and CORE).
        Prompts (52): each star in the house carries four ProximityPrompts
        on its own keys (never the seats' E, nor the held item's R and T):
        WAVE (F, gamepad X: it waves back), PHOTO (V, Y: it holds its pose
        8 s for photo mode),
        AUTOGRAPH (G, B: it signs; the player's card is granted, firing
        CardGranted once per player and star a session, and put in the
        hand) and TOAST (H, R1; shown while its party is seated, taken
        only from a player seated at its table or the next: builder2's
        Toast at the table's GrillKey, ToastedWith per star). A player's
        presses on one star are 2 s apart at least. The four share one
        Attachment on the star's root, so they stand in a column on the
        screen, Prompts.Stack px apart through their UIOffset, TOAST at
        its end (CelebPrompts.rise). Kit.Celeb.Prompts.
        Photocards (53, 58, 62, 65): a 0.6 x 0.9 card, both faces
        SurfaceGuis in frames, gradients and built-in fonts (CelebCard
        from Kit.Celeb.CardStyles): UNBROKEN graphite with a signal-red
        slash, the wordmark, the member's name and role and a silver-ink
        signature; HAN SEOAH a cream film still in sprocket holes; GLITCH
        MOON a holographic player card; LENA KWON the team's navy and
        orange livery with her number; HEXA a black flyer with a red
        hexagon; MARA JUNG a lookbook print; CHEF ODA RYU charcoal washi,
        his portrait in chef whites over an inked plate, a brush signature
        across the plate's foot and a vermilion hanko. Every line of type
        keeps the card's margin and stands clear of the other type and the
        motif's shapes (tests/card.luau). No Moonlight branding. Celeb.hold welds it
        in the right hand, shown the way a photocard is: pinched at the
        grip attachment's point, hanging from the fingers with its front
        ahead and its top leaning back a little, pushed out only as far
        as it must go to clear the hand and the forearm (CelebGrip from
        the parts' sizes, Kit.Celeb.Card.grip). On an R15 arm, once the
        hold animation is uploaded (Kit.Celeb.Card.hold, HoldFoodChest;
        its id 0 until then, when the arm hangs and the card hangs at the
        side), the holder's client plays it looped over the right arm
        (ReplicatedStorage.DalbitCeleb.CardHold) and the server turns the
        card for that pose, so it is held out in front of the chest, as
        the Model "Held" (HeldItem the star id,
        HeldKind Card), known by its own reference since builder2's Eat
        names its held model Held too; what the hand held first goes (a
        glass, bottle or food back through builder2's Eat.drop), and the
        card, only it, goes when the hand takes something else. Values in Kit.Celeb (the roster, the
        animations, CardStyles, Prompts, Sidestep) and the garments' in
        Kit.Npc.Garments.
  Bar tablets and the champagne tower (phase 6b2, decisions 19, 22, 24,
        34, 73)   Each lower bar has a tablet place on its counter top
        (Build's lowerBar at barTabletAt, Kit.tabletPlace: the middle
        of the counter, TabletInset in from the front, turned as the
        stools' sitters face; a counter prop never stands on a tablet
        place's footprint, the square of the tablet's width round it:
        Props.offTablet drops one that would, so UMBRA's middle stool
        has no tumbler, and the cart's ware keeps off its place at
        cartLayout's tabletAt): GlassBar_1 "GLASS BAR" (the glass bar's stools, 7
        seats), Umbra_1 "UMBRA" (82), Eclipse_1 "ECLIPSE" (ECLIPSE
        and its VIP booths, 72); and GlassBar_Lounge "BAR LOUNGE" (the
        bar lounge, 35), a tablet place with no tablet (Tablet false)
        at its seats' centre on the floor: each group its own table on
        its bar's one menu (brief 23 answer 11; the titles, Name, are
        Kit.Bars.Places' groups'). Build.placeSeats names every Seat of
        a group's zones in its seat Folder after each of those zones
        builds, so a rebuild of either keeps it whole. The bars' 6a
        bartenders (GlassBartender and B, UmbraBartender, ClubBartender
        and B) work their bar's lane (zones Bar:<Place>), make at their
        counter posts and fetch from their bar's pickup (Plan
        GLASS_BAR_PICKUP (47, 14) and UMBRA_BAR_PICKUP (167, 72), half
        an aisle past the counter's west end; SERVICE_BAR_PICKUP (152,
        197), half an aisle inside the strip's south end; each a plan
        walk target). ServerScriptService.DalbitBars.Bars lays a
        delivered tray for any tablet place's key (bars, cart, jeongja)
        at its seat (the tray's seat, else the owner's SeatPart): the
        pieces of builder2's FoodRules.layPieces (the grill tables'
        rule; an item with no rule warned), TableItems entries with a
        Seed under Workspace.DalbitFood/Tables/<key> (a folder with no
        Centre, so each entry is judged near or far by its own Pivot)
        naming their seat, spaced by FoodModels.footprint on the top in
        front of the seat (downward casts past non-colliding parts and
        bodies along a way from the seat, out to half a booth: the
        highest surface of the first thing above the seat's top, each
        piece wholly on it; the facing where its top takes the widest
        piece, else a way turned up to Fan either side, the seat's own
        furniture's table first: a booth's corner seat, a banquette's
        seat between two tables; Kit.Bars.Lay); the pieces with no place
        there go to builder2's ServerScriptService.DalbitFood.SeatServe
        .lay (the nearest top within reach and in sight, the seat's own
        booth or banquette table included; the rest at its place's
        tablet within reach; with no top or no such tablet the first
        glass handed to the diner; what is left on the open floor beside
        the seat); an NPC party's tray (no seat)
        is not laid. A CHECK at a tablet place is brought by a Server
        covering its area (the seat group's zone, else its place):
        ServerFloater covers the cart's places (Kit.Cart.Place) and
        ServerLowerD covers ECLIPSE (Lower.Eclipse). The DALBIT CHAMPAGNE TOWER (ECLIPSE only) stands on its VIP
        booth's table (the TowerAt Attachment, toward the booth's open
        end; the table's bottle service stands toward the back, off the
        tower's Footprint, Props.offFootprint): thirty coupes in four
        square tiers on a black tray with a brass rim (BarModels), with
        a POUR prompt its orderer alone sees (ReplicatedStorage
        .DalbitBars.TowerClient), on an Attachment in the tray a seat
        prompt's height over the top coupe. The pour puts a coupe in the right hand
        of everyone seated in the booth and the orderer (HeldItem
        ChampagneTower, HeldKind Glass, the Held model by reference
        through CelebHeld), takes that many coupes off the top and
        starts builder2's toast with them (kind Tower, key Eclipse_1);
        the tower goes when its booth has stood empty for SittingGrace.
        A coupe goes on the put-back key, when the hand takes something
        else or with the character. Dancing with a glass in the hand in
        ECLIPSE (DanceHud for players, ClubLife for its dancers) plays
        the uploaded GlassHold arm override at Action2 over the dance
        (ReplicatedStorage.DalbitClub.GlassHold). Values in Kit.Bars;
        offline tests studio/services/ServerScriptService/DalbitBars/
        tests/run.sh and studio/club/tests/glasshold.luau, the places and
        their seats, the towers' clearance and where a drink lays at
        the bars' booth and banquette seats in build_mock_test.
  Host desk (brief 29, brief 68 (a); 6c-design 32-33; HostDesk, HostDesks,
  HostRooms, HostCalls, HostRules, Kit.Party)
        A player hold: a table held for players is claimed in Claims by an
        owner HostRules marks as one; NPC parties (and celebrities,
        through Seating.choose) skip its table, every player's Sit still
        shows on it; nobody sitting there, it counts as free for the seat
        reserve (SeatGroups.view's kept seats), so a reservation never
        uses up a zone's free tables nor sends an NPC party home.
        Desks (Kit.Party.Desks): the main desk (Desks.Main, the default
        wherever a desk is optional) is the reservation tablet; every
        Attachment tagged Desks.Tag in the Workspace whose attribute
        Desks.KeyAttribute is a string key is another desk (the sky
        car's bay stand: Desks.SkyCar, led by the bay's host). HostDesks puts a tagged
        Attachment HostDeskPoint with its DESK prompt at each (on the
        tablet; beside each site, moved and gone with it), and
        HostDesks.at says which desk a player stands at. Grouping, offers
        and the lead run per desk, one leader per desk; rooms, holds,
        JOIN MY TABLE, the picker (a player host's tablet takes every
        desk's requests, and its HOST panel does not show which desk
        asked), the VIP host's bound (HostDesk.vipBound) and the trail
        are the house's, the same from every desk. A desk key no desk
        has is warned once (its parties are sent, not led); of two
        sites with one key, the first by full name is the desk.
        TABLE FOR N: players at one desk (within DeskReach of its point,
        on its floor) who share a Roblox party (Player.PartyId) or are
        friends (Player:IsFriendsWith, cached) reaching it within Window
        (20 s) of each other are a group, never across desks; each
        member's client (ReplicatedStorage.DalbitNpcs.PartyHud) shows
        TABLE FOR N there on F (gamepad Y), beside the desk's DESK prompt
        on E. A press asks for a table at that desk
        (HostDesk.request(players, desk)). With no player host's picker
        set (HostDesk.setPicker, builder5's 6c2) the NPC host takes it at
        once: the best-fitting free grill table (HostDesk.freeTables:
        every seat unoccupied and unclaimed, no player's place held
        there, fewest spare seats) is held for the party (HostDesk.assign)
        and each member counts at it before sitting (Setting.lead, the
        Player attribute LedTable); a table on the desk's floor, that
        desk's host (HostDesk.setLeader(fn, desk); Life's host at the main
        desk) leads them to (to the first seat's approach, LeadPause
        there, back to its post; no bow while away), one on another
        floor, or from a desk with no leader, they walk to; either way their clients mark it YOUR TABLE (LabelLift over
        the table top, always on top) until their place is there. A request waits RequestTimeout (180 s) for a table, then
        is dropped (a player host's picker or not). The hold judges each
        member alone: one who left, sat elsewhere, finished their place
        there (the check, the place's hold away) or never sat within
        ArriveTimeout (120 s) drops out; it ends when nobody is left, so a
        member still walking keeps the table after another paid. A party
        that includes a room's booker may be led to that room. While a picker is set
        requests wait for the player host's tablet; setPicker(nil) hands
        them all to the NPC host. Each desk's DESK prompt opens
        HostDesk.openHost for a player host (HostDesk.isHost), else the
        DESK panel, which closes when the player walks off the nearest
        desk point.
        A bench slide passes over or onto player-held seats too.
        JOIN MY TABLE: the MENU panel's JOIN chip (beside CHECK at grill
        and trench tables, while ReplicatedStorage.DalbitFood.PartyClient
        exists) calls PartyClient.openJoin(): a bottom-centre card of the
        other players in the server and CANCEL; a pick invites them (one
        invite every InviteGap). The invitee's card reads "KYLE INVITES
        YOU TO TABLE 12" with JOIN and NOT NOW (NOT NOW after 10 s),
        standing over PlaceClient's switch card; one pending invite each,
        the newest replacing, none to a player already at the table. JOIN
        (refused while waiting or held for, or with a place anywhere),
        while the inviter still sits there, holds a free chair of the
        table for them, counts the table as theirs, marks it YOUR SEAT on
        their client, and the host of the desk they stand at leads them.
        Private rooms: the DESK panel (DeskPanel, an edge panel centred on
        the right as MENU, no close button) lists ROOM 1 to ROOM 4 (the
        north rooms) and the SOBAN ROOM (west room 2), each with a door
        glyph, FREE, BOOKED or BOOKED | YOU, and a row action: BOOK, RELEASE
        (lit) on the player's own, BOOK unavailable on another player's
        room or while the player holds one; one booking per player, booked
        at any desk, and the same room from every desk.
        A booking holds every seat of the room's grill tables (a player
        hold; seats an NPC party still sits in become the booking's as it
        leaves), writes the booker's name on the room's brass door plates
        (parts tagged DalbitDoorPlate with Room = North1-4 or West2, one
        line in LabelFont at SIGN_LINE, SIGN_MARGIN in, a long name shrunk
        to DOOR_PLATE_MIN_LINE then cut, no ellipsis; every plate of the
        room, washed by the host desk wordmark's washer while booked;
        no plate, no name; HostRooms) and lights
        its screens warm (LS12's occupancy glow: Kit.Light.CaseGlow on
        each ScreenFabric and LeafFabric part, toward the corridor). It
        lasts while the booker is in the server, until RELEASE or they
        leave, and then everything it added goes. RELEASE also drops the
        booker from every hold at the room's tables (a hold nobody is
        left in ends) and ends their place there (Setting.unassign).
        No lock: anyone may sit.
        The booking trail (brief 38; HostTrail, TrailRules, TrailClient,
        Kit.Party.Trail): the booker and the members of a hold at the
        room's tables each see their own trail of small brass chevrons on
        the floor, about 2 studs apart, from their feet to the room,
        flowing toward it in a slow wave (still under REDUCE MOTION) and
        hidden in photo mode; nobody else sees it. The server computes
        each member's path (PathfindingService, to the approach of the
        room's seat nearest them; Workspace streams, so a client's navmesh
        may lack the way) and sends it to that player alone on the remote
        ReplicatedStorage.DalbitFood.Remotes.PartyTrail; their client
        draws it in a Workspace folder of its own (DalbitTrail). It is
        redrawn from the feet as they walk on or stray, hides off the two
        dining floors (or with no path) and comes back on return, and
        ends when they sit in the room, on RELEASE, on their CHECK or when
        they leave.
        ReplicatedStorage.DalbitFood.Rooms carries each room's booker
        (name, and <id>By their UserId). The command bar's bridge:
        ServerStorage.DalbitHost.HostCall (Invoke(name, ...), HostDesk.
        CALLS, HostCalls' calls). The remote: ReplicatedStorage.DalbitFood.Remotes.Party.


15. UI AND BRAND
----------------
Screen HUD (brief 88, docs/ui-spec/88/plan.md). Use this section for
screen layout and client ownership across systems. The system sections
describe the gameplay rules, server state and world displays.

HudHost collects measured claims against one HudViewport snapshot.
HudRegions places them around safe insets, chat and movement controls.
HudRailLayout packs the visible right-edge discs with one fixed
Kit.Display.ScreenGap between neighbours (section 29).
EdgeSlot owns the open edge panel. A window starts near the middle of the
rail and keeps its top as content changes. Scroll the body when it reaches
the lower safe limit. Header navigation returns to the parent page.
HudFocus routes keyboard and pad actions. Read sizes, spacing, motion and
text roles from Kit.Display through HudLook and HudText.

  MOON      MoonHud uses MoonBrowser and MoonTabs. ProfileState owns the
            profile, MoonRequests queues requests and MoonPane receives
            results. MoonEdge and MoonSheetView also serve DANCE and EMOTE.
  PHOTO     PhotoCamera owns the camera, PhotoSheet the controls and
            PhotoExtras the effects. PhotoHold covers both existing HUDs
            and new arrivals. GoalsHud and MoonToast use MoonStatusView.
            FlashNotice counts only time shown. The staff Banner in the
            Band region follows the server deadline even while hidden.
  DINING    MenuPanel uses MenuNavigation and MenuState. DiningWindow
            hosts DiningPage content with DiningLayout and DiningComponents.
            PartyClient lends JOIN the open menu's seat lifetime. GuestPages
            supplies the picker, incoming invitation and private rooms.
            DeskPanel follows the desk prompt. PartyHud keeps the world
            marker. Hotbar binds tools and input to CarryBar. TabletFace
            draws the tablet. ServiceRings supplies the delivery and away
            arcs. WrapBookView presents the wrap book.
  SERVICE   WorkSurface hosts WorkSheet pages. WorkPages supplies WorkHud,
            WorkCard, BarHud and HostHud. DjLinePages serves DjLine and
            MixLineHudView. MixConsoleView lays out the live instruments
            while MixPanel retains their inputs. STAFF is separate below.
  TRAVEL    TravelSlot gives LiftTravel, SkyCarTravel and PilotTravel one
            LeftStack claim. The lift lists served stops highest first.
            The rider destination picker takes focus and landing leaves
            jump free to stand. VipTravel runs inside MOON. SkyCarVip and
            SkyCarMarker wait for bay service availability. Player checks
            are in docs/detail-notes/88/transit-play.md.

The brand is a discreet brass wordmark, "달빛 MOONLIGHT" (Korean +
Latin), at the core door and on the host desk (brass text on a dark-stone
plate) and on the mega-deck band facing the city, and in the hall the hanji
lantern (L5) lettered "달빛" over "MOON" and "LIGHT" (section 5). It is the house's only brand sign.
The venues' names stay quiet: ECLIPSE shows its name on a small backlit plaque
beside its flush door and on the lit wordmark photo wall in its vestibule
(DECISIONS "ECLIPSE detail" 9b). HWA lower has the brass "화 HWA" floor inlay
at the stair foot, its exit signs and a staff-only sign (section 6). A floor
zone-name inlay reads upright along the main direction people arrive from
(the user, DECISIONS 5c2-7). The other signs are subtle brass plates
lettered in dark stone (SurfaceGui text), Korean over English (item 9): in
each lift lobby the directory (brief 19 items 4 and 10, the user's "Two
columns": 달빛 MOONLIGHT across the plate, then two columns, each floor's
number beside its venues, one to a row: "151층" beside "화 HWA", "150층"
beside "화 HWA" with "ECLIPSE" under it; its line sized from the plate's
width, Kit.Detail.DIRECTORY_FILL, about 0.33 on the lobbies' 3.1-wide plate,
each label fitted to its row by Kit.fitLine) and the floor number (151층 FLOOR 151 on the main floor,
150층 FLOOR 150 below: the user, item 23.6); the restroom plates (남자 화장실
MEN, 여자 화장실 WOMEN); the core door's reveal and the lift lobbies carry no
restroom sign and no menu (the user, brief 08 item 26); the stair's top plate
(아래층 DOWN with the lower floor's venues) and foot plate (위층 UP with the
main floor's); the fire stair's plate (비상계단 FIRE STAIR); staff-only plates
(직원 전용 STAFF ONLY) on the service lift's and the kitchen's doors; a 화 HWA
plate on the host desk; the main floor's exit signs (비상구 EXIT, white on
ExitSign) over the core door and the far sides of the sliding openings and by
the fire stair; and each grill place's number
(L2). ECLIPSE is named in English only (the user, item 23.7, against rec);
nothing names UMBRA.
House UI kit (the user, 2026-10-30; docs/ops/rules.md "Screen UI"): every
screen UI and the lifts' digital displays take their look from Kit.Display,
published by ServerScriptService.DalbitDisplay.Display as attributes of
ReplicatedStorage.DalbitDisplay: black glass (Palette.Water's colour) at
GlassTransparency with a faint LED edge, cool-white LED text and lit rings
(Palette.LedWhite's colour), unlit text at LedDim, flush black-glass buttons
with a thin ring (RingWidth px) that lights on the selected, queued or active
option. On the lifts' 3D displays (SurfaceGuis): digits and names in the
label font (LabelFont), the direction arrow and the car panels'
door symbols drawn as dot bitmaps (Arrow, DoorOpen, DoorClose), the arrow
stepping ArrowTravel of its height each ArrowPeriod while its car moves.
Screen UI has no dots and one face: every screen text is made and set
through ReplicatedStorage.DalbitPlayer.HudText (studio/player/client/
HudText.luau) in Kit.Display.HudFont at HudFontWeight. Words are capitals
except player input and track titles. HudLook.screen supplies compact and
regular metrics. HudFontMetrics measures text for layout. The gate
studio/gates/tests/screen_text_test.py checks screen text ownership.
Tipsy indicator (brief 37 answers 116 to 123 and 127 to 129;
ReplicatedStorage.DalbitPlayer.TipsyIndicator and TipsyIndicatorView,
geometry from TipsyIndicatorRules and Kit.Food.Tipsy.Indicator). Its Corner
claim keeps it clear of movement controls and the hotbar.
HudIcons' glass at IconSmall in the
Secondary role (55%), no plate, inside a thin ring (the glass's own stroke)
that is the tipsy meter: empty sober, full at SPINNING, filling clockwise
from the top as drinks count and draining as they wear off. Under it a row
of four 4 px dots, one lit (Primary) per level reached. It fades in at the
first counted drink and out when sober; as a dot lights or goes out the
glass and ring brighten to full for about a second (not under reduce
motion). Not interactive; hidden in photo mode with every HUD. It reads the
local player's state from TipsyClient (level and changed for the dots, the
meter's amount and activeChanged for the ring and its showing).
Sky panel (staff only; phase 5d, DECISIONS 5d-19): staff are the place's
owner (the creating user, or the creating group's owner) and the members of
Roblox group 802018614 (Kit.Atmosphere.Staff), not phase 6's roleplay staff.
The server asks Player:IsInGroupAsync once per player and keeps the answer for the
session (a failed check passes no one and is retried every 30 s, at join
and for requests alike, so a failing group service isn't asked per
request), and sets
the Player attribute SkyStaff on staff, so only their clients build the
panel (SkyPanel, ReplicatedStorage.DalbitSky, RunContext Client). The STAFF disc opens
StaffWindow, a WorkSurface with the categories from PanelLayout.GROUPS.
EVERYWHERE has TIME, RAIN, DRONES, SKY CARS and BANNER. VENUES has MUSIC,
CROWD, LIGHTS and LASERS. PEOPLE has VISIT and TELEPORT. Each category
shows its current state from its controller's rail summary. PanelVersion
follows ReplicatedStorage.DalbitSky.BuildVersion for the build stamp.
Rojo reads the director's gitignored studio/sky/client/BuildVersion.txt
(main commit count and short SHA). VersionText validates it.
Choosing a category opens its live controller under a STAFF breadcrumb.
Back restores the category list's scroll position and focus. CLOSE exits.
VENUE chips (MUSIC, CROWD, LIGHTS, LASERS) head their pane, one
setting chip per venue, one chosen; the pane opens on the venue the staff
member stands in, else the first (PanelLayout.venueStart), and the controls
under the chips act on the chosen one. TIME: one flow of setting chips, the
jumps in the day's order (Kit.Atmosphere.Panel.Keys: SUNRISE NOON GOLDEN
SUNSET BLUE NIGHT) then CYCLE; RAIN: ON OFF AUTO STORM (STORM,
WeatherConfig.Storm.cue, is a thunderstorm from now with no end, as ON is
rain; section 9); DRONES: one action pill, START and, while a drone light
show is live, STOP (it ends the show now) with LIVE on the rail (READY
while none is); TELEPORT:
an action pill per target, group by group (Kit.Lifts.TeleportGroups:
MOONLIGHT, SEOUL TOWERS, HANMADANG, BELOW), each group's pills in a flow:
MOONLIGHT's available floors lowest first, G STREET, 150 LOWER,
151 MOONLIGHT and 152 NARAE
(from Kit.Lifts.Floors' keys and English names, as the lift HUD shows each
floor), then each Seoul tower's floors under its own heading in SEOUL
TOWERS' place (NEEDLE, GUST, SKY GATE, each its banks' stops lowest first:
LOBBY, TERRACE and the sky stop, which reads SKY DECK on NEEDLE and SKY
GARDEN on SKY GATE (Kit.SkyGarden.Name), as SKY GATE's legs' park stops
do: LiftFields.chips, TeleportTargets.towerGroups), Hanmadang's FLOOR
(on the audience floor, west of the stage) and MAIN ENTRY (on the entry
plaza, where Dalbit-daero ends), and its levels below
(Kit.Lifts.ExtraTeleports, then the Seoul banks' teleport points that
SkyTeleports adds at server start from the Seoul plan,
studio/sky/SkyTeleports), in that order (the Panel's Teleports,
TeleportLabels and TeleportGroupOf, one per pill, and TeleportGroupIds and
TeleportGroupLabels, one per group). A group with no pills draws nothing,
and each group's heading stands over its pills only while more than one
group has pills (ReplicatedStorage.DalbitSky.TeleportTargets.headed). A time
chip jumps to that time and holds it; CYCLE runs the automatic 20-minute day
on from the time held, with no jump. The chips of the cues in force are
selected, read from SkySync's Cue and RainCue, and TIME's and RAIN's rail
rows name them; every control and rail state follows the state, never the
tap. A press fires
ReplicatedStorage.SkySync.Request with ("Cue", a time), ("RainCue", a rain
cue), ("Drones", On) (a show from now; nothing while one is live; section
13), ("Drones", Off) (ends the live show now; nothing while none is) or
("Teleport", a target's key); the server drops any request that isn't
a known cue or target or isn't from staff. Before the staff check or any
reading of the value, a request must name a known request, carry a value
of at most Staff.valueMax bytes (the longest banner in four-byte
characters) and pass the sender's DalbitShared.Limiter, one request of a
kind per Staff.requestGap (the lifts' tap floor), so scripted spam from
anyone never reaches the group check or the parsers (StaffRules.admit; a
refusal there warns once per reason). Each control (a request, and for
MUSIC its zone; not its value) has its own limit, Staff.gap (0.5 s): pressing
different controls quickly always works, and a repeat of the same control
within its limit waits and is applied when the gap ends, a newer repeat
replacing the waiting one (latest wins): one waits per control at most and
only a repeat under Staff.requestGap is dropped (StaffRules.press,
release). The chat commands /sky (a time or cycle), /rain (on, off,
auto or storm), /drones (DroneConfig.Commands; /drones off ends the live
show) and /tp (any published target key, case insensitive) use the same
staff check. At server start SkyTeleports filters the house list through
TeleportTargets.available using LiftBanks.moonFloors. SkyStaff accepts
only published keys with landing points. An absent 152 lobby leaves
no staff chip or /tp destination for that floor.
A teleport lands on that floor's lift lobby floor, FrontStep (3.5) in from
the west bank's doors at the lobby's middle, before its middle door, facing
into the lobby (Kit.Lifts.Teleport; plan 61.5, 134 on every floor); an
ExtraTeleports target lands on its own point, facing the same way. The
server refuses it, with no word and no fade, while the player is in a lift
car (LiftCar), seated, dead or already teleporting; otherwise it fades the
player's screen to black (Panel.TeleportFadeOut, 0.5 s; a black sheet in
the ScreenGui TeleportFade, above the panel, enabled only from the fade
out to the end of the fade in), streams the spot in, moves
the character by PivotTo and fades back in (TeleportFadeIn, 0.5 s).
Staff tools (phase 5q, DECISIONS 5q-b3-1 to 5q-b3-4; VISIT phase 6b2): more
categories on the rail, every word English. MUSIC: VENUE chips, one per
staff zone (Kit.Sound.Staff: HALL, HWA, ECLIPSE, HANMADANG), then the chosen
zone's TRACKS heading with SKIP and PAUSE as action pills on its right
(PAUSE reads RESUME, lit, while paused), then the zone's list in force as
list rows, each by its short title in its own case (Kit.trackTitle: the
library name without its credit), the playing one chosen with PLAYING
(PAUSED while paused) on its right; the rail shows how many zones play (2
PLAYING), or PAUSED while only paused ones stand (section 14;
PanelLayout.music and musicRail). CROWD: VENUE chips, HOUSE then each show
venue (ECLIPSE, HANMADANG; Kit.ShowCrowd.Venues), and the chosen one's
chips; the rail shows the chosen one's state (PanelCrowds). HOUSE: setting
chips LOW NORMAL BUSY EVENT, one selected and named on the rail (the pure
ReplicatedStorage.DalbitSky.CrowdRow). A level sets
ReplicatedStorage.DalbitNpcs.Crowd's Level (the NPCs' server makes and owns
it). EVENT turns the event mode on: the server keeps the sky cue, the hall's
and ECLIPSE's lists, the crowd level and ServerStorage.DalbitClub's Event,
then sets the sky to Night, both zones to their party lists, the crowd to
Busy and the club's Event true (b4's dancers). A level pressed while it is
on ends it first, putting back what it kept with the crowd at that level
(StaffRules.crowd; Kit.Atmosphere.Event). While SkySync's EventLocked is
true (an automatic event night; Kit.Atmosphere.Panel's LockAttribute and
LockReason, Kit.Atmosphere.EventNights' own) EVENT is selected, the levels
are unavailable (HudChips' Unavailable: dim, taking no press), and the
reason stands under them in the Disabled role. HOUSE is the restaurant's NPC
crowd. A show venue's chips (brief 42; Kit.ShowCrowd; PanelVenueCrowd): AUTO
OFF LOW NIGHT FULL, the venue's setting selected, with the state in force on
the rail (the setting, or AUTO with the level it resolves to: AUTO (NIGHT)).
AUTO follows the clock (LOW by day, NIGHT while the sky is dark, FULL while
the venue's event is on); the others hold their level until set back to
AUTO. HANMADANG has an EVENT action pill under its chips, lit while its own
event is on: on, its zone's party list is in force, off, its normal list
back (section 14, Placed zones). Hanmadang follows only its own event,
ECLIPSE the house's. A chip sends ("VenueCrowd", "<id> <setting>") and EVENT
("VenueEvent", "<id> On" or "<id> Off"), each venue paced on its own;
neither is locked on event nights, and neither has a chat command. The state
lives on one Configuration, ReplicatedStorage.DalbitShow.VenueCrowd, per
venue Setting_<id> (the staff's setting, AUTO at start), Level_<id> (the
level in force) and, for Hanmadang, Event_<id> (true while its event is on);
the sky server (SkyVenueCrowd) is its only writer, resolving every level
again on each change of SkySync's NightDark and Event and of the venue's
setting or event, and the show system's crowds read it. The chips follow the
Configuration, never the tap. The one set of rules is
ReplicatedStorage.DalbitSky.VenueCrowdRules (offline test
studio/sky/tests/venuecrowd.luau).
Pending outline (brief 49): the panel's requests are one-way with no
acknowledgement, so a pressed control that changes a state (TIME, RAIN,
DRONES, MUSIC's SKIP, PAUSE and rows, CROWD's chips and EVENT, LIGHTS, LASERS,
VISIT's RANDOM and rows; not BANNER or TELEPORT) has its outline pulse from the
press, its fill and label unchanged, until the state it waits on changes,
whoever changed it, a new press in its row replaces it, or
Kit.Atmosphere.Panel.PendingSeconds pass, when the panel just shows the state
in force. It fades over Kit.Display.PendingPulsePeriod and holds steady under
REDUCE MOTION. A press asking for the state in force starts none. The one rule
is ReplicatedStorage.DalbitSky.PendingRules, run by PanelPending (ui.pending)
and swept by every panel refresh; HudChips.pending draws it on a chip's ring and
HudPulse.outline round a list row (offline test
studio/sky/tests/pendingrules.luau).
LIGHTS (PanelLights; brief 36 answer 12 keeps it, in the spec's components):
VENUE chips, the show venues (ECLIPSE, HANMADANG: Kit.ShowCrowd.Venues'
labels for Kit.ShowVenues' ids; PanelVenues owns the choice), then BLACKOUT
DROP, STROBE BURST, LASER SWEEP, FOG BLAST, AUTO, CONFETTI as action pills
in a flow (ClubLightsNames.KINDS and Label). A pill sends ("Lights", "<venue
id> <kind>") for the chosen venue (VenueCrowdRules.value's shape); /lights
<kind> (LightsRow.Commands, any case) sends the kind alone, through the same
request and checks. The server reads either shape (SkyShowLights.read: the
kind checked against KINDS, the optional venue id against Kit.ShowVenues'
ids) and hands it to ServerScriptService.DalbitClub.ClubLights.request
(section ECLIPSE LIGHTS) with the venue named, or the one the player stands
in (ClubLights.venueOf) where the value names none; each venue paces on its
own, FOG BLAST and CONFETTI each on their own control. Never locked, so
event nights take it too. The running cue's pill is lit as this client shows
it, ECLIPSE's ClubLightsRig or Hanmadang's StadiumLightsCues (the local
player's ClubLightsRunning, the rig's own end: BLACKOUT DROP at its drop,
LASER SWEEP after its bars), else AUTO, and the rail names it; FOG BLAST and
CONFETTI are momentary actions beside it, each lit from its own channel's
stamp (LightsFogAt, LightsConfettiAt) for its length
(ClubLightsConfig.FogSeconds, ClubBlastsConfig.Confetti.Seconds;
LightsRow.window), then at rest.
LASERS (PanelLasers; brief 51 item 82): VENUE chips as LIGHTS', then FAN,
GROUP and VENUE as action pills (ClubLightsNames.Laser.LEVELS and Label), at
rest. A pill sends ("Lasers", "<venue id> <level>"), read as LIGHTS' (the
level checked against Laser.LEVELS, the venue id optional), to
ClubLights.laser with that venue, which stamps LaserLevel and LaserAt on its
Configuration; the laser engine (LaserForce) forces a shape at that level
from the next downbeat. The rail shows AUTO: the panel reads no forced level
yet (PanelLayout.laserState is where the level in force goes). A press's
outline pends until LaserAt changes on the chosen venue's Configuration.
BANNER: a full-width text field (HudInputs.field, the staff's own case; at
most Kit.Atmosphere.Banner.Max, 100, characters), then SEND, an action pill
(or Enter); the rail shows SHOWING while a banner is up (BannerAt over
Fade, Hold and Fade). The server folds the text onto one line, filters it for
broadcast (TextService FilterStringAsync, then
GetNonChatStringForBroadcastAsync; a failure refuses it) and sets SkySync's
BannerText and BannerAt, answering the sender ("BannerAnswer", Taken or
Refused): the field clears only on Taken while it still holds the text
sent, so a refused banner stays to send again; every player's Banner (ReplicatedStorage.DalbitSky,
RunContext Client) claims the top Band for the filtered text. A new banner
replaces it. Cover and photo mode leave the server deadline running.
The requests are ("Music",
"<zone> Skip|Pause|Resume" or "<zone> Pick <key>"), ("Crowd", a level),
("Event", On; /event also Off), ("Banner", text), ("Visit", key), ("Lights" and "Lasers", above),
through the same request as the sky's: staff only, each control its own
0.5 s limit with repeats waiting their turn, values
read by ServerScriptService.DalbitSky.StaffRules. Chat: /music <zone> <verb>
(hall, hwa, eclipse or hanmadang, stadium also taken for it; skip, pause, resume, or pick <track by
key or title>), /crowd low|normal|busy, /banner <text>, /event [on|off]
("/event" alone flips it) and /visit <chip or key> (seoah, oda ryu,
han_seoah, random; any case).
VISIT (phase 6b2, decision 70), in PEOPLE: RANDOM as an action pill (the
Panel's VisitRandom), then the acts UNBROKEN, SEOAH, ODA RYU, GLITCH, LENA,
HEXA, MARA as list rows (Kit.Celeb.StaffChips, published as the Panel's
VisitKeys and VisitLabels). RANDOM or a row starts that act's visit (RANDOM
draws one not in), up to Kit.Celeb.Overlap celebrity parties in at once; an
act in or on its way (ReplicatedStorage.DalbitCeleb.State's Visiting) shows
ON STAGE on its row and pressing it sends it home (the list takes a press on
its chosen row); one whose visit waits for a table (State's WaitingTable)
has no tag. The first act in (else the first waiting) is the chosen row,
the rail names the act in (or WAITING), and RANDOM is
lit while a VIP's visit waits for a table (the pure
ReplicatedStorage.DalbitSky.PanelLayout.visit over VisitRow). The server hands the key to the celebrity runtime
(ServerScriptService.DalbitCeleb.Celeb.visit) and answers the asking
player with ("VisitAnswer", text) (StaffRules.visitAnswer): "" for a press
it took, else the refusal's Kit.Celeb.ReasonText, which stands on one line
over the pills in the Disabled role until the next VISIT press or
the next change of the visits' state.
Event nights (DECISIONS 5q-en): nights follow the sky. The server counts
a night each time the sky goes from day to night (the Blue key): the cycle
running into it, a staff jump into it, or a hold's release into it. A hold
stops the count, and a move within the night or the day counts none, so
skipping ahead through nights counts them and a jump back within a night
stays in it. Each server counts from its own start. SkySync's NightCount
and NightDark (EventNights.CountAttribute and DarkAttribute) carry the count
and whether the count's place is dark, for the MOON panel's EVENTS tab and the club's
DJs; the one rule is ReplicatedStorage.DalbitSky.NightCount (cycle, at,
dark, dusks, onClock, new, follow, night, ahead, untilEvent). Every third night (Kit.Atmosphere.EventNights.Cadence)
the event mode goes on by itself at its dusk, through the same
StaffRules.event as the EVENT chip, except that the sky cue stays as it is
(the night's rain and moon carry on), and every player's Banner shows
EventNights.Banner. When the sky leaves that night (its dawn, or a staff
jump into the day) it ends and puts back what it kept, the sky staying on
the cue in force; held in the night it goes on. While it runs it is locked:
SkySync's EventLocked (EventNights.LockAttribute) is true and the server
refuses the Event and Crowd requests (the EVENT chip, /event, the CROWD
levels, /crowd, so a level can't end it either), dropped without a reply;
the Panel carries LockAttribute and LockReason ("EVENT NIGHT: LOCKED UNTIL
DAWN"), EventNights' own, for the CROWD row. Sky cues are never locked. A
staff event whose sky runs is taken over at an event night's dusk (the
party put back in force, what it kept kept) and ends with that night; one
started on any other night runs until staff end it. A staff event holds the
sky at Night, but the count runs on the shared clock beneath it
(NightCount.onClock, brief 19 item 11): its jump into Night and its release
count no night, an event night wholly inside it is folded into it, and a
release inside an event night hands the party to that night's auto event,
so auto events stay on nights 3, 6, 9 whatever staff do. Any other staff
hold freezes the count. The server follows the sky at each
cue and every EventNights.tick (1 s), when it takes StaffRules.nightEvent's
step; the lock is StaffRules.staffEvent, staffCrowd and refused (offline
tests studio/sky/tests/nights.luau).
Emotes (brief 88). EMOTE or the keyboard shortcut Kit.Emotes.Key opens
EmoteWheel. EmoteSheet builds a grid from the published pages. Use the
tabs or PageBackKey and PageNextKey to change pages while open.
It holds the non-dance emotes only (brief 18 item 34: every
dance is the DANCE panel's): the List's entries on its first page, Gestures
(Kit.Emotes.Groups), the 6a gestures Toast and Bow (by Kit.Npc.Anim key; an anim
not uploaded yet, id 0, is left out) and Roblox's default wave, point, cheer and
laugh (the Animation under the Animate script's StringValue of that name, played
like the others). Choosing a move plays it on the player's Animator. Choosing it again
stops it. Walking, jumping, falling, sitting, death or respawn ends it.
Locked MOON moves show their price and open the shop on selection.
Emotes and the food hand (brief 37 answers 22, 87, 88): the wheel reports the
emote it plays to the server (the Emote RemoteEvent under the Emotes
Configuration, Kit.Emotes.RemoteEmote: its key or default emote, nil when it
ends), and the server (Emotes, through the pure EmoteFood, offline tests
studio/player/tests/emote_food.luau) sets the character attribute
Kit.Food.Tools.StowFoodAttribute true while an emote or a DANCE-panel dance
plays, clearing it only when neither does, and on death, respawn or leaving.
DalbitFood puts an equipped food tool away while it is set and gives it back
after; a drink stays in hand. CHEERS TO ALL (Kit.Emotes.CheersEmote) asks the
server first (the Cheers RemoteEvent): with a drink out (the character's
Kit.Food.Eat.HeldKindAttribute, a kind of DalbitFood's Hand.DRINKS) the server
starts the food's toast (Eat.toast), which raises the real glass, and the wheel
plays nothing (reply Glass); otherwise, or when the toast is refused (a toast
needs a Glass), the reply is Empty and the wheel plays the emote as it is, the
empty-hand version.
EmotePages divides the published list between EMOTE and DANCE.
ServerScriptService.DalbitPlayer.Emotes
publishes the values on ReplicatedStorage.DalbitPlayer.Emotes (List, Groups and
DanceTabs as JSON, the shop's slices, tab and page after Kit.Emotes' own:
EmoteList.shop).
Seated poses (brief 34). While seated, EMOTE opens POSES instead.
LEAN BACK, CROSS LEGS, CHIN ON HAND and ARM OVER BACK (the short names
CHIN REST and ARM BACK come from SeatPoses.Short) play on the player's Animator
(client modules SeatPoses, SeatPoseNames, SeatPoseRules, SeatPosePlayer). A pose
holds until the player stands, picks another (picking the playing one stops it)
or picks something up (Kit.Food.Eat's held attributes); poses show dimmed while
holding something, or while a pose has no id (SeatPoses.Ids holds the four
uploads). The NPC diners use the same ids (b1).
Players' dances (brief 18 items 16 and 34): the DANCE panel's dances (on its tabs
CLUB, HARD and MORE, a grouping apart from the crowd's Kit.ClubLife.Moves sets)
play through ReplicatedStorage.DalbitPlayer.DancePlay, by the crowd's rule
(DanceTempo, brief 18 item 33): in a show venue the panel's speed slider (the
player attribute Kit.Emotes.SpeedAttribute) steps through the on-beat steps the
move offers (DanceTempo.scales: Kit.ClubLife.SliderSteps 0.5x, 1x, 1.5x and,
for a double-time move only (HardCycle under its own beats), DoubleStep 2x, its
HardCycle; each a multiple of the move's own beats at the playing track's
tempo (the shared beat's with ShowBeatDancers on, else Tempo_<key>),
DanceTempo.speed, kept within MaxRate where its loop's start
lands back on the beat grid, in whole bars from a bar up; a slow move offers
0.5x, 1x and 1.5x, a double-time one all four), on club tracks and hard tracks
alike, one notch per step, the label showing the step ("1.5×"). Untouched (the
attribute unset) it sits at the default notch: while the event is on (SkySync's
Event on the clients) or a hard-set track plays (HardTracks) a double-time
move's HardCycle (2x), as the crowd dances it, else 1x. The dance starts on the
beat at its step (DanceTempo.position) and, while hyped, is phase-locked every
LockTick. Elsewhere the slider is smooth from SliderMin to SliderMax (0.5x to
2x) and the dance plays at its base tempo times the slider's value. Roblox's
default dances (dance, dance2, dance3) have no beat data, so they play at the
slider's value everywhere, with no beat start, no lock and no bounce. Each client reports the dance it plays
(the Playing RemoteEvent under the Emotes Configuration; an anim dance only) to the server's
DanceSession (ServerScriptService.DalbitPlayer.DanceSession, run by Emotes),
which tells Emotes as a dance begins and ends, for the StowFood attribute (the
emote wheel's paragraph). The
glowsticks are gear, not a dance (brief 18 item 27): each player carries them as
a hotbar Tool (brief 37 answers 16, 44, 131, 135; ClubStickTool in
ServerScriptService.DalbitClub, pure rules ClubStickToolRules, offline tests
studio/club/tests/sticktool.luau), named ClubNames.Tool.Glowsticks, given for
each character in the Backpack (one only), with no Handle and not droppable, and
marked as DANCE gear (Kit.Food.Tools.GearAttribute = GearDance), so the hotbar
rings it violet and never counts it toward Kit.Food.Tools.Max. Equipping it puts
a stick in each hand (ClubDance.sticks, seen by everyone) over whatever the
player dances, or none; it is Roblox's one equipped tool, so equipping the
sticks puts a drink away and equipping a drink puts the sticks away. The DANCE
panel's GLOWSTICKS toggle asks the server (the Sticks RemoteEvent), which
equips or puts away the same Tool (ClubStickTool.set), so the switch and the
hotbar drive one state. The client equips the Tool itself, so the server puts
the sticks on or takes them off at most once per Kit.Emotes.SticksGap, with the
Tool's state once that gap has passed, and quick flips end in the real state.
A player's dance reports apply at most once per ReportGap: one within the gap
is held (the latest) and applied when it ends, so a quick switch is never
lost, and a stop, death or leaving applies at once and drops it
(EmoteLimits.playing). Toggles on (SticksGap) and the wheel's Emote and Cheers
(ReportGap) go through one per-player DalbitShared.Limiter in Emotes.
The sticks stay till the Tool is put away, death or
leaving, and the toggle is lit while the server's Player attribute
Kit.Emotes.SticksAttribute is true. The crowd's dancers pick them up as a dancing stint starts
(Kit.ClubLife.StickShare, more in the event, StickClubber times as likely for a
clubber, never a hype DJ) and keep them for the stint, drawn again when the event
mode changes mid-stint so the share follows the mode at once. Inside ECLIPSE (the
ClubMin..ClubMax box, vestibule included) every stick, the Neon and its PointLight, takes
the wash colour of the client's own ClubRig (brief 27): ClubRig writes the wash on
ReplicatedStorage.ClubLife as the client-local attribute Kit.ClubLife.StickWashAttribute, and
the client script StickColor (ReplicatedStorage.DalbitClub, with the pure StickTone) rescans the sticks every
StickScan and colours them each frame; outside they are StickColor, the UvViolet. Across the
boundary the colour fades over StickFade, at once with REDUCE MOTION on. The DANCE panel's
JUMPSTYLE PAIR (on HARD) dances Jumpstyle and shows a JOIN ProximityPrompt (Kit.Emotes.PairPromptName
on its HumanoidRootPart, Kit.Emotes.PairRange studs) to the others. A player who
triggers it is set Kit.Emotes.PairGap in front of the picker, facing them, both
start on the server's clock (picker Jumpstyle, joiner JumpstyleMirror); whoever
moves, jumps, stops or dies leaves, and the other carries on alone with the
prompt back. Tests: studio/player/tests/dance.luau and wheel.luau.
Loading screen (phase 5q; Kit.Loading; ReplicatedFirst.Loading, a
LocalScript running the module LoadingScreen, from studio/first/): from the client's first frame
a black sheet over the whole screen replaces Roblox's default loading
screen; once the game has loaded (so ReplicatedStorage.DalbitDisplay and its
child Configuration Loading are there, ServerScriptService.DalbitDisplay.Display
publishing Kit.Display and Kit.Loading, and HudText with every module it
requires; HudText is required in a pcall), Kit.Display's black glass lies over it
and the wordmark fades in (the HUD spec's panel 18): 달빛 over MOONLIGHT,
both through HudText in the HUD face (the Hangul in Roblox's built-in
Korean fallback), in LED white, 달빛 at KoreanTextSize over MOONLIGHT
at LatinTextSize, LineGap apart, px at Kit.Loading's ReferenceHeight (the
height the spec draws the whole screen at, so the wordmark keeps the spec's
share of the screen), scaled by the viewport's height and shrunk to
MarkWidth of its width on a narrow screen, its middle on the screen's
middle (LoadingRules holds the geometry). Behind each line a soft glow, no
copy of the words: GlowLayers round plates in the LED colour, each a step
wider, out to KoreanGlow or LatinGlow past the line's ink and together
KoreanGlowPeak or LatinGlowPeak opaque. It sits
above every house GUI (DisplayOrder) and over the topbar's inset (so a
GuiObject's AbsolutePosition there reads the inset above where it is drawn). It holds
until the game is loaded and the local character stands on a floor or sits
in a seat (the floor round the spawn has streamed in; LoadingRules, test
studio/first/tests/loading_rules.luau) and the wordmark has held at full
for HoldTime after its fade in, at most MaxWait from the start, then fades
out over FadeTime and is destroyed. Nothing is
copied into ReplicatedFirst: if the Kit values are not there once the
game has loaded, or HudText fails to load, the black sheet goes at once.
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
DESIGNS, TIER, OWN, TAXI_ROUTES, TAXI, DETAIL for the constructors' own
sizes, in its marked 5d block CITY for the city's lights and CLOUDS for
the cloud deck, and in its 5o block FALL_Z), exported as ContextPlan; the
build is section 20, the towers' full height section 21.
Scale             Inferred, as no scale was set: an R15 is ~5.5 studs
                  ~1.65 m, so 1 stud ~0.3 m (the 240 plate is 72 m, a
                  20-stud floor 6 m). With the junction ~600 m up, the
                  ground is at z -2000 (GROUND_Z), where the district
                  (section 23) stands; every tower rises from there.
Haze              Measured under the frozen Atmosphere (camera-only
                  captures from the south looking north at the building,
                  docs/context-captures/00a-00d): massing reads at about
                  half contrast 280 studs from the facade, is a faint ghost
                  at 680 and nearly gone at 1,380, and barely thins with
                  altitude; the fog reads grey-teal: reads within ~500,
                  ghost by ~1,000, gone by ~1,400 (FADE_READ, FADE_GHOST,
                  FADE_GONE). The rings are placed by it; the detail no
                  longer stops at it (section 21).
Sun corridor      Bearing 256 deg (14 deg south of west), 5 deg up, kept
                  clear of every tower (a context_plan.py check), so the
                  low sun keeps grazing the south facade and sets in a gap
                  seen from the west glass.
Rings             Near (about 300-500 from the plate), mid (about 600-800)
                  and far (about 900-1,000, framed in the portal axis
                  gaps): a tower's ring places it and orders its city
                  lights (section 13); every tower carries the one detail
                  set, TIER, from the ground to its crown (section 21).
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
                  on about a quarter of the floors (TIER lit, OWN lit),
                  ground to crown, with dark people silhouettes on every
                  tower. No Light instances.
                  Through the evening they wake floor by floor and warm
                  toward Context.Finish.NightGlow at night, on each
                  client only (section 13, CityLights).
Cloud deck        Banks of cloud below the junction, z -220 to -400,
                  under the taxis, on each client only (section 13).
Own tower         Moonlight's host tower continues the plate's 240 x 240 from
                  its podium at the street (OWN.lobby_floors floors over
                  GROUND_Z, round the G lobby hall: section 23) to the
                  deck bottom and from the deck top to +2000 (OWN.top: the
                  ~1,200 m megatall of section 1), with a crown frame and
                  a mast. Its faces sit Plan.GLASS_IN inside the plate
                  edge, so the mega-deck bands read as projecting transfer
                  slabs. Dark TowerGlass, the junction's fins
                  (Plan.FIN_STEP), corner piers, a slab edge every floor
                  (Plan Z_MAIN - Z_LOWER) and lit floors with people over
                  its whole height. The sky junction repeats
                  OWN.junction_gap (600) above the deck top and below the
                  deck bottom, and fills MOONLIGHT's old slot between
                  the deck bands (Plan.Z_DECK_BOT to Z_DECK_TOP). Three
                  junction storeys: JunctionBelow (decks, the eight ring
                  columns, an inner glass room with a lit ceiling, lawn
                  and trees), JunctionMid (MOONLIGHT's old slot, brief 81)
                  and JunctionAbove (floor 181), the last two the same
                  storey, closed and out of reach (section 24). Each
                  meets its neighbouring segment face to face; the
                  tower is its own model outside Workspace.Dalbit.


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
                Kit.Palette (re-exported from KitPalette) and Kit.Finish
                (section 7), light colours and
                Kit.Light (9), Kit.Motion (13), Kit.Sound and Kit.Audio
                (14), Kit.Lifts (22),
                Kit.Detail (every finish dimension, timing and seed, one
                entry each; derived entries such as VENT_BRASS and
                FRONT_SET computed from others), part helpers (box, boxAt,
                cylinder, segment, subtract, light, folder, chunk), and the
                joint helper (Kit.Joint and Kit.run, item 10). Each 5c3
                module keeps its Kit.Detail, Kit.Light, Kit.Motion and
                Kit.Finish entries in its own marked Kit section (five:
                Build/Dining, Build/Hall, Build/Service, Build/Circulation,
                Build/Architecture, each between its "phase 5c3" banner
                and its "section end" line).
     KitPalette a strict forwarder Kit requires as its sibling: it returns
                ReplicatedStorage.DalbitShared.KitPalette
                (studio/services/ReplicatedStorage/DalbitShared/), the one
                module holding Kit.Palette, the frozen swatches (section 7),
                which the clients' Kit requires as its own sibling. Read the
                Palette through Kit.
     Snapshot   one sorted line per part, light and audio instance, with a
                checksum: proves two builds identical (docs/TOOLING.md).
     SkyCarRecipes  the accepted Lens sky car's recipes (brief 68 item 76):
                docs/detail-notes/68/sky-car-lens-recipes.json carried
                verbatim as one string; never edited by hand.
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
                  ends, stacked panels), portalEnd (the balustrade, either
                  end), balustrade (shoe + glass on a straight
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
       DataCentre  GUST above the restaurant (brief 91, section 36).
                  Kit.DataCentre.Enabled adds Build.DataCentre's system
                  to Build.SYSTEMS and enables the house stop and local
                  shuttle. Regenerate GUST's façade with the same switch.
       Residence  Residence.build assembles Private Residence 1 in
                  construction coordinates outside Build.SYSTEMS
                  (briefs 92 and 93, section 37). For the saved apartment
                  use Residence93Fitout in Edit. It places only the
                  detached changes on the building frame.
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
                  loungeTable, booth (A11) and backBar take opts;
                  horseshoe and horseshoeLayout (the bar lounge's booths,
                  brief 20); for HWA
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
       ClubLasers  ECLIPSE's laser-engine lasers (brief 55): eclipse
                  builds the twelve, each a model named its emitter id
                  (Booth1-4, Walls1-6, Stacks1-2) with its Lens, Origin
                  and Target1..N beams, on its mount; make, dims. Their
                  pieces are ClubLaserLayout's plain data (unit, onTop,
                  bracket, pendant, bar), for the offline test
                  studio/build/tests/club_lasers.luau
       Dining     the main floor's dining (5c3) from Plan's DINING_*
                  tuples: zone (grill places with their chairs, benches and
                  Seats, booths, banquettes, the floor-seating platform,
                  window ledges, stations) and props (settings, numbers,
                  station ware); CHAIR, TABLE and SETTING, the main floor's
                  options the terrace reuses; places, placeCount,
                  numberPlate, gallery, budVase, pitcher, pos
       Hall       the hall and host side (5c3): build and props (waiting
                  lounge, meat fridge, desk top, coffee bar with its tap
                  tower and mirror, living and wine walls, head planters,
                  vase plinths, seokdeung and lotus, the hanji field and
                  moon, the hanji lantern); its layouts pure, with runs and
                  boxes for the offline test
       Service    the kitchen's H2-H6 pieces, the terrace (heater,
                  lightString, blanket), garden (lounger, umbrella, pine,
                  herbs, telescope, leanRail), gameTable, cabanaDressing,
                  the drinks cart (cart and cartLayout, phase 6b2) and
                  the channels' ripples; Service.Runs, its runs as plain
                  data for the offline test (the cart's frame, canopy,
                  valances and counter edge among them)
       Circulation  the restroom pairs (restrooms), the lift lobbies
                  (lobby), the stair's cap rail, nosings, pendant and plates
                  (stair) and the main floor's signs (signs); the pure
                  rooms, fit, lobbyPieces, capRuns, runs, stallPanels
       Architecture  the main floor's I2-I6, I9, I10, inlays and mats
                  (main), every piece first as plain data (plan)
       SkyCar     the sky car's template (brief 68), outside Build.building:
                  SkyCar.template(parent) builds the accepted Lens car from
                  SkyCarRecipes at edit time into ServerStorage, named
                  Kit.SkyCar.Names.Template, each element stamped with its
                  Fingerprint, each rig a Model carrying its Rig* attributes
                  by SkyCarNames' sign rule; SkyCarAdditions (studio/build)
                  holds the trim the accepted recipes lack (the tail plates,
                  the end lamp pairs and the belly landing light), in the
                  recipes' frame and record shape, built after them by the
                  same builder and cache; the runtime
                  (ServerScriptService.DalbitSkyCar.SkyCarBuild) clones it
                  per Home pad (docs/detail-notes/68/runtime.md "The cars")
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
       MusicRooms Script template (RunContext Client) cloned into the
                  Building's Sound folder: sets every music zone's fader
                  and the club's filter by the listener's floor and room
                  and the doors into ECLIPSE (section 14).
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
                at least 1 / FLASH_CALM_RATE), LASER_RISE, LASER_MIN_Z
                (VIP_RISE + COUNTER_Z + AVATAR_H + LASER_HEAD_CLEAR) and
                LASER_MAX_REACH (the club box's diagonal). The engine's
                mounts: Kit LASER_BAR_W and LASER_BAR_H (the booth's bar),
                the halo's hanger values for the pendants, CLAMP_T and
                HEAD_YOKE_T for the bracket arms; Plan CLUB_LASER_STANDOFF
                (a wall lens off its wall's face, which Kit asserts clears
                the deeper acoustic panels).
     pucks      PUCK_R, PUCK_H, PUCK_GAP, PUCK_SET and PUCK_REACH;
                Kit.Light.TablePuck, TablePuckLow and TablePuckUp.
     the rest   Plan CLUB_RIG_MIN_Z (twice AVATAR_H), CLUB_RIG_GRID (the
                rigging grid the line arrays and the VIP speakers stand
                on) and CLUB_ARRAYS; Kit HEAD_* (sizes, speeds, scan, the
                VIP heads), FLASH_ON, LEVEL_SMOOTH,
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
   HwaOpen, Nook, HwaExtras, HwaDecor, HwaDetail, HwaCoves, HwaCeiling,
   Eclipse and Umbra in Build.ZONES, all but HwaDetail, HwaCoves and HwaCeiling with
   props in Build.PROPS. The main floor's zones are Main/Hall, Lounge, Dining,
   Kitchen, Restrooms, Lobby, Stair, Architecture and Water, EastWing/Dining
   and Portal/Terrace, Lawn and Garden, with props for Main/Hall, Dining and
   Kitchen, EastWing/Dining and Portal/Terrace; phase 5c3 also adds
   Lower/Restrooms and Lower/Lobby (no props).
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
   other restriction. The one jump-prevention measure is the updraft at the
   fall edges (section 32): a wind, not a wall.
7. The context (sections 16, 20) is built by its own kit,
   ServerStorage.DalbitContext, mirrored byte-for-byte in studio/context/:
     ContextPlan  generated by studio/context/context_plan.py; never edited
                  by hand. Context values (tower slots, designs, the TIER
                  detail set, own tower, taxi routes and motion, the
                  constructors' sizes in DETAIL, the fall height) go into
                  context_plan.py
                  first: run it, keep its checks passing (sun corridor,
                  gap to the plate, taxi clearance to the plate and to
                  every tower's extents; and checks_5d: a city-light
                  window for every lit tier, the cloud deck thicker than
                  a puff, the puffs' life within PARTICLE_LIFE_CAP, every
                  taxi route over the deck's top by CLOUDS.taxi_gap),
                  then re-export ContextPlan.luau and push it.
     Context      the constructors and one recipe per design; it reads
                  building values, the plan -> world mapping, Kit.Palette
                  and the part helpers from DalbitBuild's Kit and Plan,
                  read-only, and its own finishes from Context.Finish.
     BuildRoot    names the DalbitBuild every Edit-time constructor here
                  builds with: the DalbitBuild beside this DalbitContext
                  (in ServerStorage the live one; in a folder holding
                  clones of both, the clone), else
                  ServerStorage.DalbitBuild. Every constructor requires
                  the kit through it.
     TaxiMotion   the client motion Script template (section 13).
     The ground district (section 23): DistrictPlan (generated by
     district_plan.py), District, Shophouse, Shops, StreetKit (the one
     constructor of each street piece), Traffic, CarModel,
     DistrictSound, and the client Script templates CarMotion and
     StreetSound. SKY GATE's park (sections 24 and 27): SkyGateParkPlan,
     its runtime page (generated by tools/rs/seoul-facades's towers run;
     never edited by hand), SkyGateParkSound (its sound's constructor,
     run by Build5o.context), JeongjaRoute (the tea attendant's way, which
     Bars reads), and the glow's client Script template SkyCeilingGlow and
     its recolour queue SkyCeilingQueue, which the Seoul build clones onto
     SKY GATE's painting. SkyGardenPlan (generated by skygarden_plan.py)
     and SkyCeilingPlan (generated by skyceiling_plan.py) are the Rust
     crate's inputs for the park and the painting.
     maple_plan.py generates the house's Korean maple for both plans
     (each loads it with runpy) and Context.maple draws it. Build5o,
     the place build (below).
   Rebuild: Build5o (a ModuleScript run only from execute_luau, never at
   server start) builds the context and the district unparented from a fresh tree (a temp Folder holding clones of
   DalbitBuild and DalbitContext, so BuildRoot resolves the cloned kit),
   yielding after every chunk, and swaps each into the place a chunk per write, the live one
   to ServerStorage as <root>_Pre5o; Build5o.settings sets
   Workspace.FallenPartsDestroyHeight (section 25). The 5o place run
   takes no snapshot rows or .sums for the context or the district; the
   Building is rebuilt for its unlocked lift leaves.
   Recipes in docs/TOOLING.md and docs/detail-notes/5o/place-runbook.md.
8. Modules reach the place through Rojo: default.project.json at the repo
   root maps the module and Script templates of ServerStorage.DalbitBuild
   and ServerStorage.DalbitContext, this README, the lifts
   (ServerScriptService.DalbitLifts: Lifts, Dispatch, LiftBuild,
   LiftServer; ReplicatedStorage.DalbitLifts LiftClient, Rumble, LiftGui;
   section 22), the house UI kit's publisher (ServerScriptService.
   DalbitDisplay Display; section 15), the
   ECLIPSE and house life scripts, the shared NPC modules
   and ServerStorage.DalbitAnims (section 14), the sound scripts (studio/sound/,
   section 14) and the sky scripts (studio/sky/: ServerScriptService.DalbitSky
   Sky; ReplicatedStorage.DalbitSky SkyCycle, CityLights, Weather, SkyPanel,
   SkyRead and RainLevel; sections 9, 13, 15), the house UI kit
   (ServerScriptService.DalbitDisplay Display) and ReplicatedFirst (studio/
   first/: the loading screen, section 15) to their mirrors. Every other
   service a script could go into is pre-mapped to an empty directory
   under studio/services/ (docs/ops/rojo.md), so a new feature only adds a
   directory and never needs a project change or a serve restart. Every
   node ignores unknown instances and sets no property, so Lighting,
   SoundService and the rest keep their values; never the building. The director serves it from the main checkout,
   always on, with Two-Way Sync off, so every mirror merged into main writes
   into the place at once; builders work in their own worktrees and go live
   by merging into main. Rojo never deletes an instance it does not map. The
   README's mirror reaches it through a .server.lua symlink.
   Recipes in docs/TOOLING.md and docs/detail-notes/rojo-setup.md.
9. Structural lock: Kit.structural sets the Kit.STRUCTURAL attribute and
   Locked on the fixed architecture, so the editor can't drag it (scripts
   are unaffected); every new structural piece uses it. Anything that
   opens or moves stays unlocked: the lift door leaves on every floor
   (they open: section 22), the cars, the taxis, the signal lamps.
   Everything under Workspace.DalbitSeoul is locked, lights included,
   because it's generated: a hand edit is lost at the next regeneration,
   and an unlocked part outlines the whole model on hover. Lights outside
   DalbitSeoul keep the normal rule. Each Seoul section's lock table
   refuses a part without its flag (seoul_towerkit_values,
   seoul_below_locks, seoul_production_locks, seoul_landscape_base,
   seoul_towers_locks).
   studio/gates/locks.luau runs with the snapshot gates. A hand edit to
   structure goes back into render_plan.py or the Kit, or a rebuild undoes
   it (docs/TOOLING.md, "Structural lock").
10. Joints (binding, the user, 2026-10-30; phase 5j): linear members that
   meet (rails, glass, dividers, trims, nosings, strips, edges, frames) build
   through the Kit joint helper, Kit.run, and pass studio/gates/joints.luau,
   which runs with the snapshot gates. Kit.run(parent, name, points,
   section, finish, opts) builds a run from its corner points through
   Kit.Joint.plan: each member sized from point to point; a right angle
   butted (the through member to the other's outer face, the other stopping
   on its inner face; or a corner block), any other turn mitred with two
   wedges; a free end on its point, an end abutting a through member on its
   near face (a wedge filling an angled T), or a plumb cut (a pitched member
   ending on a vertical line). The gate reads every visible block, cylinder
   and wedge under the Building as a plain record and Kit.Joint.audit pairs
   each linear member's ends with its family's (one Material and Color, a
   section within JOINT_SECTION) within JOINT_REACH, as end, lap, corner or
   tee joints: a run-on is a tee only when it ends on another part, so a
   stub in the air still flags; a member shorter than JOINT_REACH pairs each
   end on its own. Any gap, out-of-plane or out-of-height offset over
   JOINT_TOL (a tenth of SEAM_W) that no other part fills is an offender;
   accepted exceptions go in the gate's EXEMPT list with a DECISIONS row.
   The joints and coplanar gate runs in Studio on the Building; on 5o's
   place run it runs on the Building only, offline on the constructors
   built on a mock (the user's rule: no long non-yielding run in Studio;
   docs/TOOLING.md). The context, the district, the traffic and the lift
   cars are not gated.
   The same gate runs the coplanar check (z-fighting; Kit.Joint.coplanar):
   no two visible faces facing one way in one plane within COPLANAR_TOL may
   overlap; a decorative piece or a meeting member stands COPLANAR_SET off
   its host face (DECISIONS 5j-36 to 5j-47).
   Both checks read every bound with Kit.Joint.rounding's slack (a float32
   rounding of the records' largest coordinate, as Studio keeps parts): a
   value set exactly on a bound reads as on it, so the Building gives one
   verdict on any building frame (Kit.Building), turned or not.
   The geometry is pure (plain arrays, no Roblox types), so the offline tests
   in studio/gates/tests/ run it with the luau CLI: joints_test (the
   planner and the audit), joints_shell_test and joints_club_test (5j's
   fixes), dining_joints_test, hall_joints_test, service_joints_test,
   circulation_joints_test, circulation_build_test and architecture_test
   (each 5c3 module's runs, 0 offenders), and build_mock_test (the whole
   Building and the slice on a mock of the Roblox API, driven by
   build_mock_test.py: it catches a constructor's runtime error and counts
   parts and lights per system, zone and light name). Before it builds,
   build_mock_test.py fails on any Kit.Detail, Kit.Light or Kit.Motion name
   defined twice in Kit.luau: a later section's value would silently
   override an earlier one's.


18. CURRENT BUILD: SHELL AND FIT-OUT OF BOTH FLOORS
---------------------------------------------------
Workspace.Dalbit.Building, built by Build.building: the whole 240 x 240 plate,
both floors, fitted out: the main floor, portal and east wing (phase 3) and
the lower floor (phase 4), lit and with sound (phase 5b), with ECLIPSE in full
detail (phase 5c1), HWA lower and UMBRA in full detail (phase 5c2), every
joint built by the joint rule (phase 5j) and the main floor, portal and east
wing in detail with the restrooms, lobbies and stair (phase 5c3), and its
sound for phase 5d (section 14), and its walls as a room of GUST (brief 66,
the Room system below). The place's live Building is built from main
596512cb2 (brief 66's walls turn, 2026-11-13): building.sums 58,558 rows
(checksum 461340516), 57,473 parts, 459 lights, 7,904 structural parts (all
locked), 0 unanchored, 870 seats; the 24 lift landing leaves are unlocked
and not structural (section 22); Workspace holds 400,508 parts.
ServerStorage.Building_PreGustRoom holds the Building as it stood before
the walls turn, until brief 66's phase gate. The slice 536 parts,
vertical-slice.sums 545 / 227674723 (Build.slice builds no Room). The part
cap is in docs/ops/rules.md "The part cap" (the whole place: Moonlight, the
context, the Sky Garden and the ground district, with streaming). Its root
also holds Ambient, the client motion script (section 13). One folder per
system; the fit-out sits in zone folders inside them, props in each zone's
Props folder:
  Structure  Mega-decks below (-12..0, dropped under the dance pit and the
             sunken lounge) and
             above (68..80), their bodies and the main slab's edge
             Kit.Room.CladIn in from the plate edge behind Room's cladding,
             with no edge bands; main slab (16.2..19.8) with the
             stair void, a shallow recess under each water channel
             (Slab_ChannelRecess, top 18.7) and bare-slab ledges outside the
             facade glass; eight mega-columns and the cruciform B2, 0..68,
             in 2-stud bands with brass rings.
  Core       Both floors: banded outer walls, the 12-wide core door with
             brass pocket leaves, the lift lobby (dark stone walls, floor and
             ceiling at +14 with its dim fill, six pairs of graphite lift door
             leaves, shut in Edit, not structural, slid open by the lifts:
             section 22, a spot over each pair on a hidden carrier), the
             service lift door (west on the main floor, north below) and the
             fire stair door (lobby back wall above, core north face below),
             both closed.
  Stair      The monolithic U-stair with its guards, the void balustrade and
             the light shaft (section 5). The guards build through Kit.run
             from Stair.guardRuns: the sloped guards end on plumb cuts and
             meet the landing's band flush at GUARD_JOINT_W and
             GUARD_JOINT_E, the band hanging a riser below the landing's
             underside (headroom under it 8); the void balustrade's shoe and
             glass are one run through its corners (Facade.balustradeRun,
             the one owner of the shoe and glass specs, as for the pit and
             VIP rails).
  Envelope   Main-floor facade bays on all six facade runs (glass 20..68,
             no fins; at each plate corner a square MULLION_D post owned by
             the west or east line, the meeting line's glass, sill and head
             stopping on it); the lower floor's glass and mullions (0..16)
             all round, no fins: TowerOak panels (Kit.Room.Finish.Oak) in
             front of HWA's solid walls, EclipseGlass
             (TintedGlass) on the five panes along ECLIPSE and UMBRA
             (LowerNorthPortal, LowerNorthWing, LowerEast, LowerSouthPortal,
             LowerSouthWing; Plan.TINTED_GLASS), the south glass split at
             x 144.
  Room       MOONLIGHT's walls as a room of GUST (brief 66; Build/Room and
             Build/RoomSteps; docs/detail-notes/66/gust-room-design.md
             sections 3 to 6 and 13 to 15), built after Envelope, its
             Steps zone last. Kit.Room.Built is the one switch: off, the
             Building has no Room folder, and the fins, the deck edge
             bands, the closed corridor ends and the uncut lean rails and
             telescopes come back. Every value is Kit.Room's, every finish
             a Kit.Room.Finish role naming a Kit.SeoulTowers.Finish entry
             (Stone TowerConcrete, Joint, Steel TowerSteel, Oak TowerOak,
             Glow, Fixing TowerAccentMetalGust: GUST's titanium). The
             keep-outs (Kit.Room.KeepOut) are reserved first: every piece
             stands inside the plate but the steps and the corridor ends'
             deck pieces; the near-view strips and plates that stand
             Kit.Room.Proud past a keep-out face are exact declared
             entries (Room.Declared, RoomSteps' PAST). building.sums rows:
             Room 1,408, Room/Steps 1,645.
             Room: the stone base on the S and E faces and the N face east
             of the steps (a kerb, two courses jointed on the mullion
             lines, quoins at the SE and NE corners), a stone cap round all
             four under the lower floor; the steel band at the main floor
             with two titanium fixing plates on each mullion line; steel
             caps on every mullion and corner post, their full height; the
             upper band (a steel lintel over the glass head, the oak frieze
             and battens, a steel lip, the warm line in TowerGlow under the
             roof deck); the joints on the kerb and the cap
             (Kit.Room.Detail).
             Room/Steps (Kit.Room.Steps): five sitting steps, Tiers, Rise
             and Tread, on the W face and the N face to its east cheek
             (Kit.Room.KeepOut.StepsW, StepsN), facing the park; a stepped
             stone cheek at each open end, one corner block a tier at NW,
             the stone backing behind them; walking aisles at the house
             riser, steel nosing lines on every tread, joints on the risers,
             treads and cheeks; and 192 oak seat pads (Seats, the house's
             mobile Sit prompt, players only, no NPC seat group) with steel cleats
             and board lines.
  Main       8 x 8 stone floor (the slice bay's field unchanged plus the rest
             of the interior, its tiles trimmed to the channels), the south
             oak raft (every raft with brass slat caps and turnbuckled
             hangers, G2), the kitchen's east wall (12 high) with its door
             leaf open flat against it; no Furniture folder (the slice's
             two tables build in Main/Dining). Zones (parts, offline): Hall
             2,045 + Props 400 (host desk and wordmarks, DJ, channels with
             cubes, standing tables, the waiting lounge, meat fridge,
             coffee bar, living and wine walls, head planters, vase
             plinths, seokdeung, the hanji field and moon, the hanji
             lantern; DJ gear, the desk top, the fridge's trays, the
             coffee bar's kit, wine bottles, lotus, vases), Lounge 60,
             Dining 10,244 + Props 1,785 (core-side and north rafts; the
             grill places west of the portal with their chairs, booths,
             the banquette, the platform with its sobans, the hall's
             window ledges, three stations; settings, numbers, station
             ware), Kitchen 478 + Props 180 (kitchen raft, counters,
             cooking line, trough hood, island with the butcher's block
             and dish pit, pot rack, pass with its gantry, butcher display
             and meat rail, counter wall, back upstand, pantry shelves,
             walk-in door, hand sink; pans, stockpots, meat, food trays,
             rack plates, onggi, rice sacks, tins), Restrooms 159 (the
             block, both rooms), Lobby 86 (the lobby's pieces and signs and
             the house's signs outside it), Stair 52 (cap rail, nosings,
             pendant, plates), Architecture 948 (I2-I6, I9, I10, inlays,
             mat), Water 2 (the ripple sheets).
  Portal     Glass lines at x 144 and x 200 for the full depth with their
             sliding openings (panels parked); paving (the slice strip's
             field plus the north field); LawnBed, the full lawn with kerbs;
             the slice cabana and terrace grill (with the seating response
             and its ember light); at both open ends the balustrade to the
             west gate post and the Kit.Room.Gate opening with its two
             posts, guards and deck piece (section 5; Facade.portalEnd's
             gate; no wall over it: the updraft, section 32); the oak-slat
             soffit for the full length. Zones (offline): Terrace 2,546 + Props
             430 (five more terrace grills, six heaters, six light
             strings, the drinks cart's 156 parts (its body and canopy
             frame structural; its fridges, fittings, stools and lights
             not) with its 2 stools' Seats and 3 lights; settings on all
             six, the cart's bottles, glasses, napkin and utensil boxes),
             Lawn 340
             (two more cabanas with their dressing, the game table),
             Garden 600 (11 planters with trees, pines and the herb box, 10
             loungers, 4 umbrellas, 2 benches, 2 lean rails ending on the
             west gate posts, 2 telescopes, none inside Kit.Room.Gate).
  EastWing   8 x 8 stone floor (its envelope is the x 200 glass line and the
             facade). Zone (offline): Dining 6,426 + Props 741 (the wing
             raft round C1-C3, the banquette and its eight 6-tops, eight
             2-tops, the window bar, the station; settings, numbers, station
             ware).
  Lower      Floors (HWA BlackStone 16 x 16 tiles, UMBRA Walnut boards,
             ECLIPSE Black; UMBRA's and ECLIPSE's run to the facade
             mullions); the dance pit (riser, step at -1, floor at -2, step
             and floor PolishedBlack, glass rim rail on the step with the
             plan's three openings); the sunken lounge (SunkenLounge: its
             floor at -1 and four risers, the EclipseFloor cut round it);
             the VIP ledge (+1, glass rails outside
             its north, west and east edges, open at x 186-192; its top in
             four pieces round the dance inlay's hole); the VIP dance inlay
             (VipDance: a well floor and eight ClubLine DanceTiles flush
             with the ledge's top, locked; no lights); perimeter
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
             shakers, tongs, tasting flights), Communal 1615 + Props 336
             (counter, ember trench, the duct with its louvres, 42 stools;
             places), BarLounge 973 + Props 77
             (seven groups with lounge chairs and lamps; drinks, candles,
             menus), Rooms 3696 + Props 541 (the private rooms' grill
             tables with hoods and the seating response, Korean chairs,
             kumiko screens, sideboards, byeongpung, coat racks, art, the
             platform with its soban and cushions; full settings), HwaOpen
             518 + Props 92 (the two open-floor tables; settings), Nook
             262 + Props 65 (wing chairs, side table, floor lamp, rug,
             glass case, plant group, bench, picture light, jamb glow
             lines), HwaExtras 473 + Props 417 (the inlay, aging cabinet,
             fridges, slat screens, planters, wall shelving; salt-brick
             cuts, onggi, ceramics, books), HwaDecor 1486 + Props 251
             (brief 21: column wraps, scrolls, the tea alcove, the art
             screen, the west nook, A1's lounge; books, the tea set, tea
             lights), HwaDetail 716 (panelling, skirting and crown, column
             cladding, thresholds, door pulls, the glass bar's portal,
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
             drinks, candles, lamps, menus, books). Phase 5c3's lower zones
             (offline): Restrooms 160 (the new front, both rooms), Lobby 83;
             and Rooms gains the eight RoomDown downlights (item 25).
  Lighting   The south raft's downlight and the portal soffit light lines
             for the full length (three lines).
  Spawn      LobbySpawn: plan (68, 138), facing south.
  Sound      One model per sound zone (Sound_<zone>, 15): its hidden
             emitter carriers with their AudioEmitters, its AudioPlayers
             (looping, or one-shots the server plays), their filters and
             faders and their Wires; Sound_Eclipse also the set's fader
             and filter. MusicRooms, with a Zone_<zone> per music zone
             and a Door_<name> per door into ECLIPSE. Then
             Sizzle_Main and Sizzle_Lower (Build.sizzle): three sizzle
             loops each and a carrier with its emitter and fader at each
             of the 64 grills. 148 carriers in all (84 zone, 32 of them
             HWA's; 64 sizzle) and 31 AudioPlayers; each swing door holds
             its own DoorOpen and DoorClose players and emitter (section 14).
Every grill table (64: the main floor's 45 grill places, 29 west of the portal
and 16 in the east wing; 6 terrace; 13 on the lower floor) has the seating
response; the main floor's grills smoke and flicker, the terrace's flicker
(section 13). Seven swing doors carry DoorSwing (the flush door,
Bookcase_Hwa, Bookcase_Eclipse and the four restroom doors); the Eclipse zone's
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
sunken lounge, and EclipseFloor cut round the lounge; from phase 5c2
(traced): CeilingUmbra in Lacquer (SmoothPlastic); and, from phase 5j: the
stair's guards and the void balustrade (Kit.run, Stair.guardRuns), the facade's
corner posts and fin wedges, and the south raft's G2 caps and turnbuckles
(5c3). The shell's lawn chunk is named LawnBed.
Outside the building: Workspace.README, ServerStorage.DalbitBuild (Plan, Kit,
Snapshot, Build with Structure, Facade, Surfaces, Raft, Furniture, Walls,
Core, Stair, Fitout, Props, Club, Dining, Hall, Service, Circulation,
Architecture, SeatResponse, DoorSwing, MusicRooms, ClubRig, Ambient),
ServerStorage.DalbitContext (ContextPlan, Context, TaxiMotion) and
Workspace.DalbitContext (the context, section 20), Lighting (Sky,
Atmosphere, Bloom, SunRays, ColorCorrection; the saved golden-hour look,
section 9), SoundService (acoustic simulation on, DefaultListenerLocation
Character); the runtime scripts Rojo maps: ServerScriptService.DalbitSound
and ReplicatedStorage.DalbitSound (section 14), ServerScriptService.DalbitSky
and ReplicatedStorage.DalbitSky (sections 9, 13, 15), ServerScriptService.
DalbitPlayer and ReplicatedStorage.DalbitPlayer (Sprint: while Shift is held,
or the touch disc is on, a player's WalkSpeed is its spawn WalkSpeed times
Kit.Player.SprintScale, published on ReplicatedStorage.DalbitPlayer.Config;
the player settings, their store, panel and Mixer: section 29; Shift Lock is off,
StarterPlayer.EnableMouseLockOption false, so Shift is Sprint's; the emote
wheel, EmoteWheel with Wheel, EmotePages and the server's Emotes, section 15),
ServerScriptService.DalbitDisplay (Display: every Kit.Display entry, the
house UI kit, as an attribute of ReplicatedStorage.DalbitDisplay), and the
ECLIPSE life scripts (section 14); at run time the servers make
ReplicatedStorage.SoundSync, ReplicatedStorage.SkySync and
ReplicatedStorage.DalbitDisplay. ServerStorage also holds the 5c1 backups,
DalbitPlayer and ReplicatedStorage.DalbitPlayer (Sprint: while Shift is held
a player's WalkSpeed is its spawn WalkSpeed times Kit.Player.SprintScale,
published on ReplicatedStorage.DalbitPlayer.Config; Shift Lock is off,
StarterPlayer.EnableMouseLockOption false, so Shift is Sprint's),
ServerScriptService.DalbitDisplay (Display: Kit.Display and Kit.Loading
on ReplicatedStorage.DalbitDisplay), ReplicatedFirst.Loading (the loading
screen, section 15), and the ECLIPSE life
scripts (section 14); at run time the servers make ReplicatedStorage.SoundSync,
ReplicatedStorage.SkySync and ReplicatedStorage.DalbitDisplay. ServerStorage also holds the 5c1 backups,
deleted under docs/prompts/10-preview-publish.md after the director's review:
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
- The food loop (section 31): the toast's clink (Glass Tinks 1; Glass Clinks
  19 the drier alternative) is for the user to audition; a full house may
  pass the part cap (the user accepts it, DECISIONS b22-f10); the lower
  servers' stations by the service lift were seen close together once in
  TestPlace2, to be looked at in the place.
- Sound audition (phase 5d): every track and sound was picked by length,
  library and title (Kit.Sound.Assets); the user auditions the five
  playlists and the small sounds in Play and may swap any, Sizzle3 (Frying
  Halloumi Cheese) and the gramophone's Record first (neither heard yet).
- ClubRig's burst rate on each new club track (DECISIONS 5d-10): about five
  bursts a minute (5c1's gate); retune its Kit values if a track runs off.
- ECLIPSE's SW corner: the eighth speaker's level there against the pit
  centre, to be within the club's 4 dB; if it stays outside, move its
  sound point or add a second.
- Phase 5d's Play tests still to run: time-of-day.md section 9,
  sound-design.md "Play tests" and playtest-3.md "Play-test 4, sound"
  (HWA's even field, the club silent with its doors shut and its spill only
  near an open door, one music zone at each spot on both floors, a track
  change with no gap; docs/detail-notes/5d/).
- A staff member in ECLIPSE with both the dance panel and the sky panel
  open sees them overlap; close one to use the other.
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
  balustrade's shoe). Avatars walk them.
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
- The stockpots' steam uses the default ParticleEmitter texture; the user
  judges it in Play.
- Not yet looked at closely (phase 5c2's step agents asked for these): the
  club lounge chair at 24 parts (UMBRA), the double stiles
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
- Context LOD (phase 7): the towers' fine detail sits in "_Detail" chunk
  models (section 20), so a client LOD switch can hide it at a distance;
  StreamingMesh imposters are an option.
- Ordering flow and staff roleplay mechanics are not designed yet.
- Phase 5c3's checks in the place:
  - the joints gate: on 5j's live Building, scoped to structural members, it
    went from 496 to 483 offenders with 5j's targets cleared. About 300 are
    raft slats 0.15 below their fascias, which G2 rebuilds (re-gate after
    the swap); the rest wait for the gate's refinement (scope by family:
    structural, Glass, Neon strips and named trims, so the glass rails,
    dividers and LED strips are covered where they aren't structural;
    parallel members offset by more than their sections are no joint;
    EXEMPT rows for door-leaf seams and the parked portal panels' frames,
    each with a DECISIONS row), GlassNorth's head, mullion and sill at
    (144, 236) to look at in the place, and DECISIONS 5j-14's cases;
  - the kitchen door's parked leaf (x 34.8-35.2, y 160-168) against
    KITCHEN_PASS (6, 164, 36, 168): kitchenLayout stops the pass at the
    leaf; confirm it in the place;
  - the terrace vents' clearance over the full setting (the vent's
    underside 3.0 against the table top 2.6);
  - Ambient's new effects in Play: the smoke, the ripples, the flicker and
    sway, the fans; the grill smoke keeps the default texture (the steam
    uses the engine's smoke texture, item 25) and may read as sparkles;
  - the moon jar's Neon glow (Kit.Moon's Scale), and ECLIPSE's north glass lines' L1
    corner (the "different depth" in the user's capture);
  - for the pathfinding gate, hold the four restroom doors open (HoldOpen)
    with the other swing doors;
  - the locks gate's structural count for the Building.
- The west stair inner guard's T with its slot guard keeps a 0.667 step: its
  flight's nosing at LANDING_N stands above the landing, and a flush joint
  there would leave an unguarded pocket (DECISIONS 5j). Kept.
- ECLIPSE life (phase 6e, docs/detail-notes/6e.md): the dancers' push
  (Kit.ClubLife.NpcHeft 3) is the user's to judge in Play; ClubRig's
  SpectrumEnabled costs client CPU (watch it in the live F9 check); the
  dance's stop on sitting is checked by reading only; DJ control by
  players and Hina yielding the decks are a later phase.

- Phase 5o is live in MOONLIGHT (the runbook docs/detail-notes/5o/place-runbook.md
  was run 2026-10-30). Still open: the two-player rides; the 12-pair ride
  matrix, the per-item Studio looks and the sound and sky checks, all in
  docs/ops/release-check.md section 5.
- Streaming radii: StreamingTargetRadius and StreamingMinRadius can't be
  read from execute_luau; the user read StreamingTargetRadius from
  Properties, and Kit.Streets.StreamRadius (1024) mirrors it (the walkers'
  bodies appear inside it plus a margin).
- The 5o offline harnesses outside the repo (TOOLING "5o offline
  harnesses"): buildings and shops, traffic and context
  counts and b2's 5o joints harness live in session scratchpads until
  they move into studio/context/tests/ and studio/gates/tests/.

20. CURRENT BUILD: CONTEXT
--------------------------
Workspace.DalbitContext, built by Context.build from the kit in
ServerStorage.DalbitContext: the skyline, Moonlight's own tower and the air
taxis (sections 13, 16), every tower at full detail from the ground
(section 21); floor 181 is a closed storey with no garden (section 24). Built in MOONLIGHT
(2026-10-30, from main 5dd9c9e): 20,015 parts without the garden (0 lights,
19,879 structural) and 27,088 with it; the locks gate passes (the garden's
22,745 structural, all locked; 4,343 not structural, none locked). No
snapshot rows or .sums for the new context.
The skyline's and the own tower's parts are structural and locked (section
17 item 9); the taxis (8 craft of 17 parts, 136) are not.
  Skyline    A Folder with one Persistent model per slot (NW, NE-a with
             both sky bridges, NE-b, E, SE, SW, N-far, S-far, ESE-mid,
             WNW-mid, WSW-mid), each built by its design's recipe
             (ContextParts.designs) into chunk models (<slot>_Shaft,
             <slot>_Crown and so on).
  OwnTower   A Persistent model: the Base (from the podium up), Below,
             JunctionBelow, Above, JunctionAbove (the closed floor 181
             storey), JunctionMid (the closed storey in MOONLIGHT's old
             slot), Top and Crown chunks.
  Taxis      A Persistent model: the craft (Taxi<route>_<slot>, each a
             Persistent model with the attributes Route and Slot), the
             Routes folder (Route1-Route3, each with the attributes Speed,
             Craft and its world waypoints P01..Pn), the motion values
             bank_max, bank_gain, bob and bob_rate as attributes on the
             model (from ContextPlan.TAXI), the hum's attributes
             (HumAsset<i> and HumVolume<i> per take, HumMode, HumNear,
             HumFar, from Kit.Sound.TaxiHum; section 14), and the
             TaxiMotion clone (Enabled, RunContext Client), which flies
             the craft and makes each one's hum on the client.
Sky          The city's lights, their night glow and the cloud deck run
             on each client (sections 9, 13; the lights also under
             Workspace.DalbitSeoul.Towers) from ContextPlan.CITY and
             ContextPlan.CLOUDS, which ServerScriptService.DalbitSky
             publishes on ReplicatedStorage.SkySync; they change no part
             on the server, so the context's snapshot is unchanged by
             the sky.
Streaming    Workspace.StreamingEnabled is on. Every tower, the own tower
             and the taxis are Persistent (ModelStreamingMode), so they
             stream to every client whatever their distance; the Sky
             Garden's sub-models and the district's (section 23) are
             Atomic and stream in near the player.
             StreamOutBehavior and StreamingIntegrityMode are at their
             defaults (StreamOutBehavior LowMemory: nothing beyond
             StreamingMinRadius streams out but under memory pressure).
             A lift rider's destination streams in during the ride
             through an added replication focus, the doors shut till
             their client reports it in (the lifts, The ride).
LOD          The fine-detail families (mullions, spandrels, lit panels,
             people) sit in "_Detail" chunk models beside each tower's and
             each own-tower segment's other chunks, so a client LOD switch
             can hide them (phase 7, section 19).
Parts        Every part anchored, no shadow, and decor (no collision, no
             touch) except within the players' reach (section 26's band:
             it collides). JunctionAbove and JunctionMid collide nowhere
             (section 24).
Kit          ServerStorage.DalbitContext, mirrored byte-for-byte in
             studio/context/ (section 17, item 7): ContextPlan (generated),
             Context (constructors: segment, junction (with its bare
             option), crown, mast, bridge, stack, garden, tower,
             ownTower, skyline, taxi, taxis, build, and the design
             recipes), TaxiMotion (Script template, RunContext Client,
             disabled; Context captures it when the module loads), the
             district's modules (section 23), SKY GATE's park's
             (SkyGateParkPlan, SkyGateParkSound, JeongjaRoute and the
             glow's SkyCeilingGlow and SkyCeilingQueue, section 24) and
             Build5o.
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
  NightGlow    Neon          255,190,120  the lit windows' warm night glow
                                          (5d-24): never built; CityLights
                                          blends the lit panels toward it
                                          on each client
             SilverGlass, JadeGlass and FrameRed are approved as starting
             values, to be judged in the place; ContextPlan's
             SIGNATURE_FINISHES (all on) switches each to its fallback
             (TowerGlass, TowerGlass, Kit Fin bronze). Section 7's "no
             painted accent colours" governs Moonlight itself; FrameRed is a
             neighbour's.
Gates        The build runs with no errors and the locks gate passes on
             Workspace.DalbitContext; no snapshot rows or .sums, and no
             joints and coplanar gate (section 17 item 10). Recipes in
             docs/TOOLING.md and
             docs/detail-notes/5o/place-runbook.md.


21. CONTEXT TOWERS FROM THE GROUND (phase 5o)
---------------------------------------------
Every skyline tower and Moonlight's own tower carry full detail from the
ground (GROUND_Z) to the crown (brief 15 section 1 item 6, the user's
choice against the rec of near and own only).
One tier        context_plan.py's TIER (the near values) is the detail
                set of every tower: fins, mullions and grooves, a slab
                edge and spandrel every floor, lit floors with people.
                No haze cutoff: no per-tier detail range, no coarse
                banding, no -FADE_GONE lower bound. A tower's ring (near,
                mid, far) stays as its place in the sketch, the checks and
                the city lights' order (sections 13, 16).
Far slabs       Sky Park and the conservatory's towers carry floor lines
                (slab edges, spandrels, lit floors, people) and mullions
                in place of bands, a chunk per slab.
Gardens         Dragon Garden's garden floors continue every 300 below
                -300 down to the ground; mullions skip the fins they would
                sit in.
The base        The near towers meet the district at their street lobby
                pavilions (section 23); the own tower's Base starts on its
                podium round the G lobby hall (OWN.lobby_floors), which
                the district builds.
Streaming       Each tower one Persistent model (section 20).
Counts          Context with the garden 27,088 parts in MOONLIGHT, 20,015
                without the garden.


22. THE LIFTS (phase 5o; docs/detail-notes/5o/lifts.md)
------------------------------------------------------
Two banks of three passenger cars serve the available house lobbies at
G, 150, 151, 152 and 167 (section 25). The kitchen's stainless freight car
serves only 150 and 151. Anyone may ride it. At 152 change on foot to
the separate walk-to-racks shuttle or use the public stair (section 36).
Scripts         ServerScriptService.DalbitLifts: Lifts (the runtime and
                the 6a contract), Dispatch (pure Luau: one collective
                dispatch per bank), LiftBuild (the cars, call panels and
                displays), ServiceLift (the kitchen's trays on the
                service car), LiftServer (calls Lifts.start).
                ReplicatedStorage.DalbitLifts: LiftClient (RunContext
                Client: the doors' slide, the displays, the HUD, the
                passenger view and ride rumble), Rumble (the rumble's pure
                curve: a jolt, a rumble scaled by the ride's length, a
                settle) and LiftGui (the HUD's pure layout and glyphs'
                bars, the one lift arrow (LiftGui.triangle and draw) and
                its glide, the car number's pulse and the floor label
                (LiftGui.floor: 150층, G); tested offline by
                studio/lifts/tests/hud.luau). Values in Kit.Lifts; the HUD's look, spacing
                and text in Kit.Display.
Cars            Built at server start into Workspace.DalbitLifts, outside
                the Building, so the Building's snapshot never sees them
                move: Lift1 to Lift6 (the west bank from the south, then
                the east), each a Persistent model (every client always
                has every car, so a rider's cab is there wherever the
                server moves it) at its shaft, its floor flush with the
                landing: stainless walls, ceiling and
                door leaves on a stone floor, a brass handrail, a Glow
                diffuser with the LiftCar light, the operating panel, and
                the Cab (an invisible region: inside; a LiftHall interior
                zone, section 9 "Interiors"). Nothing in it is
                structural. The operating panel mirrors the HUD (the HUD
                works the lift): a black glass plate in a brass bezel
                beside the door, a round button per floor (its key
                engraved) in a grid (CarPanel.columns to a row), the
                highest first, row by row from the left, over door open
                and door close; a floor's ring lights while the car has
                that call, open and close while the doors open and
                close (DECISIONS 5o-34, 5o-37).
Car numbers     Brief 26 (the user: "Each elevator gets a Car Number"):
                Kit.Lifts.Numbers, the passenger cars 1 to 6 (Lift1 to
                Lift6: the west bank 1 to 3 from the south, the east 4 to
                6), the service car S; each car state's Number.
Landings        On every floor whose lobby is built: a call panel per bank
                (black glass in a brass bezel, an up button over a down
                one, none up on the top floor or down on the bottom, each
                marked with the lift arrow) with a ProximityPrompt per
                way ("Call lift", its ObjectText the way; E or gamepad X
                up, Q or Y down: Kit.Lifts.CallKeys), each way's ring lit
                while its call waits; over the buttons a small LED window
                (the displays' black glass and cool white): a line per way
                the panel offers, each one row, its arrow and, once a car
                is assigned, that car's number in bold after it (▲ 3;
                CallPanel.led's numberWeight; LiftGui.ledRows), the two
                centred across for the number shown, both lines
                when both ways are called; the car's number stays while
                that car stands open for the call, a call taken at once
                by a car already open there included, and clears as its
                doors begin to close (Dispatch.shown; the clients read
                ReplicatedStorage.DalbitLifts.Halls; b26-15). An
                LED display over every door (DECISIONS 5o-35, b26-11 to
                b26-14, b26-17): black glass in a brass bezel, cool white, one row
                read left to right from the left margin (spare width
                after the names): the car's number with a small 호기, a
                thin rule, then the arrow (its place kept while hidden),
                the car's floor with a small 층 (none after G) and the
                floor's Korean and English names, all on one baseline.
                Every lift display follows the world-display spacing
                (docs/ops/rules.md): Kit.Lifts.Display's margin inside the
                screen, pad inside each section, an equal ruleGap either
                side of the rule, space between the pieces, in
                Kit.Display.Unit; the type one scale, as large as fits the
                widest content (하늘정원 SKY GARDEN, every car number, every
                figure a ride passes), the car's number the largest, from
                widths LiftBuild measures with TextService at server start
                (LiftGui.displayRow); every label one line (TextWrapped
                off, its box rounded up to a whole px). While the car is
                assigned to a call at that floor and coming, and while it
                stands open there for that call until its doors begin to
                close, the door's number pulses (Kit.Display.CarPulse;
                steady for a player with reduce motion on). Each car has the same display
                inside, over its doors. Every lift arrow (the displays,
                the call buttons and LEDs, the HUD) is one solid
                triangle with softly rounded corners drawn from GUI
                frames (Kit.Display.ArrowAspect, ArrowRound): while its
                car rides it glides its way and fades each ArrowPeriod
                on the shared clock, and it rests full otherwise or for a
                player with reduce motion on. While a car's doors
                open or stand open (Kit.Lifts.InvertStates), its display
                and the one over its door where it stands fade to the
                inverted look: a solid cool white field, black digits,
                arrow and names (Kit.Display.InvertField, InvertInk,
                InvertFade; DECISIONS 5o-39). Every landing also has
                the hall's directory board (phase 5q, DECISIONS 5q-b4-4),
                on the west bank's wall between its middle and north doors
                (bare of the call panel and the console; the bench under
                it, the board's foot clear over the seat):
                the displays' black glass in a brass bezel with a lit
                screen, 달빛 MOONLIGHT over a row per live floor, the highest
                first: its key, its Korean and English names and its
                venues (Kit.Venues, which the lobby's own directory plate
                also reads for the restaurant floors). The
                hall's own floor's row is lit (RingLit), the others
                dimmer. Every lift text, on the displays, the boards, the
                car panels and the HUD, is in Kit.Display's label face
                (LabelFont, DECISIONS 5o-43). Sizes in
                Kit.Lifts.Directory, its spacing the world-display rule's
                in Kit.Display's Unit (a margin inside the screen, pad in
                each row, a gap under the title, space between the key and
                the names, a line gap between the names and the venues:
                LiftBuild.directoryLayout, DECISIONS da-1); built by
                LiftBuild at server start,
                so no Building rebuild. No calls from inside a car: while
                a player's LiftCar attribute is set, their
                client turns the call panels' prompts (tagged LiftCall)
                off, and the server ignores a call they trigger
                (DECISIONS 5o-33).
Doors           The Building's LiftDoor leaves (not structural: section
                17 item 9) and the cars' leaves are tagged LiftLeaf; each
                client slides them from the cars' attributes on the
                server clock; the server only switches their collision
                while open, so NPCs walk through. Every pair, landing and
                car, meets at the door's middle through a seam
                (Kit.Lifts.Seam): the first leaf stops SEAM_W short and a
                LiftSeam strip of matte black (Finish.LiftDoorSeam, Hood)
                fills the gap RECESS back from both faces, tagged and
                sliding with that leaf: a dark reveal between two leaves
                and no sightline through. Every leaf and strip slides the
                half door its leaf shuts plus COPLANAR_SET, the leading
                edge parked inside the jamb, off its face (5o-33, 5o-42).
                Door times SlideTime; Dwell open; someone in the doorway
                (root outside the Cab: a rider at the cab's front edge
                does not count) keeps them open and reopens closing ones,
                at most ReopenLimit times a closing, and each body
                DoorHoldMax (30 s) at most from stepping into the
                doorway (it counts till a Dwell short of that, so the
                doors close at DoorHoldMax); then not until it leaves
                and comes back (nobody is pushed). A player may hold them so; an NPC never past its party's boarding hold:
                as it ends, a guest in the doorway is set onto its car
                spot if aboard, else its lobby point (5o-45). Each
                car's state carries DoorHeld (Kit.Lifts.HeldAttribute):
                true while its doors are held open (an NPC party's hold,
                a reserved car, a reopen, open past the dwell), false
                once they start to close.
                An amber LED strip (HeldStrip, tagged LiftHeldStrip) runs
                round every lift door, on the architrave on 150 and 151,
                and inside each car: dark at rest, it pulses amber
                (HeldPulse) while the car's DoorHeld attribute is set
                (DECISIONS 5o-41).
Dispatch        A hall call (the bank's panel, up or down) goes to the
                bank's cheapest car by its time to the floor, or at once
                to a car of the bank already open there; once assigned it
                is locked to that car (a second call the same way joins
                it; no other car opening there clears it) until that car
                opens there; with every car reserved or kept it waits
                unassigned. Players win: a player's call (a panel
                prompt, not an NPC party's) that finds no car free
                takes the cheapest car reserved for an arriving party
                that is still shut, empty and not yet standing ready
                for it; that party's ticket summons another car (the
                ticket waits as before), and once its car stands ready
                the reservation is firm. Car calls (the HUD) add stops;
                each car serves the stops ahead in its direction (a car
                or hall call its way), then the farthest call against
                it, then reverses; an idle empty car moves unseen.
The ride        Stationary and seamless (the user's short ride): the doors
                shut, the car hums and its counter runs (RideNear within
                NearFloors by counter number, RideFar otherwise) while the
                destination streams to every player aboard: the car's
                landing there is an added replication focus for each
                (Player:AddReplicationFocus; their character stays one)
                till the ride's end, with a RequestStreamAroundAsync
                there. Then the car and everyone aboard move by PivotTo
                to the destination, the added focus comes off and the
                chime sounds. The doors stay shut (Dispatch's Landing;
                the HUD reads LOADING) until every player aboard (still
                in the game, alive) has had their client report the
                destination streamed in (LiftClient's Loaded for that
                ride: the car's landing leaves there present for
                Kit.Lifts.LoadQuiet, 0.5 s, with at most LoadQuietMost,
                300, instances arriving in Workspace in that window;
                brief 26 item 12, b26-18) and, when the car carries an
                NPC or a tray, Kit.Lifts.SettleHold past the move (every
                carried body and tray stands in the cab before the doors
                open; brief 26 item 11, b26-16), Kit.Lifts.ArrivalLoadMax
                (10 s) from the move at most, then open. A report that
                comes during the ride opens the doors at its end. Everyone aboard rides together: a player aboard as
                the ride started whom the server no longer sees aboard at
                its end (a lagging client's stale position) is set at
                their place in the cab as it started.
Residence view  On each ride to or from Private Residence 1, LiftRide
                carries the current camera and focus between the two
                Cab frames with the rider, before the camera handles
                input. RideCab supplies the destination pose. If the car
                and rider reach the client on different frames, LiftRide
                places the other one on the same frame. A missing RideCab
                keeps the view still. Only a false value confirms a
                stationary ride with rumble, subject to reduce motion.
Door travel     Each car leaf and seam strip uses its shut pose (LiftShut)
                and travel (LiftSlide) in the Cab frame. LiftDoors places
                them together as the car turns. Landing leaves use world
                offsets.
Ride kinds      A bank's Kind (Kit.Lifts.Kind, the car state's Kind) is
                Teleport, the ride above, or Moving (the park lift
                alone): the car glides along the shaft with its riders
                for the bank's ride time (Park.Ride, 8 s). At RideStart the
                server publishes the car model's pivot at each end
                (GlideFrom, GlideTo: CFrames on the car state, cleared
                as the ride ends) and leaves the car where it stands;
                every client places the car each frame along it
                (LiftGlide, its curve Glide: a raised-cosine soft start
                and stop of Park.Soft, 2 s, a steady cruise between) by
                its Cab alone, giving the Cab the glide's velocity, so a
                rider's own client carries them with it. A moving car is
                one assembly (A moving object moves as one unit): at bank
                start every part but the Cab and its leaves is welded to
                the Cab (WeldConstraint) and unanchored (LiftBanks), so
                it moves in unison; each leaf stays anchored apart, its
                own small assembly (any part under it welded to it),
                which the doors set from the Cab in the same frame, after
                the glide, as any car's. At RideEnd the server
                sets the car at GlideTo, carries any NPC aboard as above
                and leaves the players where their clients stood them
                (the set-back above still catches a lagging one). No
                rumble in a moving car; the hum and chime as any.
Aboard          A player any part of whom is in the car's Cab, or whose
                root is over the cab's floor within AboardReach (the
                cab's height: mid-jump); an NPC by its root in the Cab
                (Lifts.aboard); while a moving car rides, the players
                aboard as it started who are still live (the server's car
                stays at the start floor meanwhile). Aboard counts for
                the carry, the streaming, the LiftCar attribute, the
                HUD's requests, the rider keep and the void net. No jump
                locks.
Rider keep      A car whose doors open at the end of a ride with a player
                still aboard and no car call left keeps them open for
                them (its strips pulse; not while it holds a locked hall
                call: then the player rides on with it): no hall call and
                no NPC ticket, until
                they step out, a rider's floor or close request (the car
                goes on with everyone aboard, as before), or
                Kit.Lifts.StrandTimeout (20 s) from the opening: then
                every player still aboard is set out in front of the
                car's doors, facing into the hall (Lifts.front), and the
                car is free. A player riding on to a floor still called
                is never kept for.
Void net        Every Scan, a player whose root is in a shaft's footprint
                at a landing (VoidDepth, the junction's storey, under a
                live floor to AboardReach over it) and not within
                AboardReach over that shaft's car's floor
                is set back in the cab that carried them while it stands
                at that floor, else in front of that shaft's door on the
                nearest live floor.
HUD             A panel ScreenMargin in from the screen's left
                (Kit.Lifts.Hud.Side), centred in the usable height
                (under the topbar's inset), shown only while the
                player's attribute LiftCar names a car, in the HUD spec's
                look (brief 36 panel 14; Kit.Display and the shared HUD
                components, section 15): a glass panel Hud.Width (232)
                wide, its edge line included, its content 188 (the edge
                line's RingWidth and PanelPadding in from each side, as
                the spec's 2 px edge and 20 px padding); the title row
                TitleTextSize (56) tall: the current
                floor, then the lift arrow (the rounded triangle,
                Landings above; Hud.ArrowInk of a 36 px box, faded by a
                CanvasGroup), which glides ArrowGlide of its height in
                the car's direction each ArrowPeriod while it rides,
                fading in and out, every arrow in step on the shared
                clock, with a two-step trail behind it (TrailNear and
                TrailFar, at 30% and 12%); it rests full with no trail
                otherwise or with reduce motion on. While the car is
                Loading the row reads LOADING (Hud.LoadingText, at
                ControlTextSize) in the floor's place. Then a rule, a
                chip per floor (its number and its English name,
                centred; full width, RowGap apart, the highest first),
                lit while called, a rule, and two door discs (door open,
                door close: ButtonSize, the drawn dooropen and doorclose
                icons), SectionGap between the sections, PanelPadding
                round them inside the edge line. Under Hud.SmallBelow (420 px of usable
                height: a phone) the small layout: the floors in 2
                columns (the panel widens to fit them), its bottom 0.35
                of the height up, or ScreenMargin under the top where
                the screen is too short for both. Laid out by
                LiftHudLayout and computed offline (hud.luau, measured
                widths estimated); not yet captured in Studio. Buttons
                fire LiftRequest; the server honours it only from inside
                that car. The client's Loaded (The ride, above) goes on
                the same remote with the ride's number (the car state's
                Ride); the server takes it only for the car's current
                ride from a player it waits on.
Staff teleport  Staff also reach every floor's lift lobby, just outside
                the west bank's doors, by the sky panel's TELEPORT chips
                or /tp (section 15); never from inside a car. A tower
                bank's floors with a teleport point are chips of its
                tower's group (Tower banks, below).
Sound           The ride's hum (LiftHum) and the arrival chime (LiftDing),
                Kit.Sound.Assets keys, on each Cab's emitter (section 14).
Service lift    Kit.Lifts.Service: one car (ServiceLift) in the core's
                SVC_LIFT, its own bank (Lifts.banks: its own dispatch and
                call panels, no party tickets, only rider tickets: 6a
                tickets, below) on Service.Floors, 150 and 151. Its
                ServiceLiftDoor opens north on 150 and west on 151.
                The unlocked leaves in the stainless casing and the
                car's stainless gate rise into the wall over the door.
                Inside are a ribbed floor, bumper rail, caged light,
                stainless panel, trolley rack and quilted blankets on
                pegs. Call up east of the door on 150 and down south
                of the door on 151. The HUD shows the car's
                own floors (its state's Floors). The stationary ride,
                streaming, settle (a tray or rider aboard: SettleHold),
                aboard, rider keep and void net as the passenger
                cars'. Trays: ServiceLift (stand, load, Arrived, unload,
                rackFree, call): a tray welded to a rack slot rides under the
                car; load calls the car to its floor when it is not open there.
Park lift       Kit.Lifts.Park (brief 66 items 21.2 and 21.33): a bank of
                one car (ParkCar, number 7: the house's seventh lift)
                between the two fixed glass cabs of the hall's tower, its
                own dispatch, call panels and displays, no NPC tickets.
                Its stops are keys of its own, never Kit.Lifts.Floors
                (no passenger bank, NPC or teleport chip reaches them):
                ParkMain on 151 at the corridor's north end (door east;
                its figure 151 with 달빛 MOONLIGHT) and ParkCourt on J's
                court (door north; its figure PARK with 공원, the HUD chip
                PARK), published to the clients as a bank group (Towers,
                Tower_Park, each stop's Fig_). gust-hall's hall build
                makes the shaft, the cabs and plain named parts
                (Kit.Lifts.Park.Names): both stops' leaves (ParkLiftDoor)
                and seam strips (ParkLiftSeam), the cab floors
                (ParkCabFloor151, ParkCabFloorPark) and the fittings'
                markers (ParkCall151, ParkCallPark, ParkDisplay151,
                ParkDisplayPark, ParkPanel: each centred on the wall face
                its fitting mounts on, its LookVector toward the user).
                ServerScriptService.DalbitLifts.ParkLift finds them by
                name at server start (under the Building, then
                Workspace), hides the markers (Transparency 1, CanQuery
                and CanTouch off; the cab floors stop colliding too), and
                builds the car (an invisible Cab on the 151 cab floor,
                CabH tall, with the hum and chime, the operating panel at
                ParkPanel in the cabs' corner by both doors, and the
                moving glass cab, ParkCab: a TowerSteel floor plate, a
                TowerHanji ceiling with the LiftCar light, TowerClearGlass
                walls on the west and south faces and, on the east and
                north faces, jambs, a head and two car leaves a door that
                slide with that stop's leaves, all inside the cab floor's
                footprint) and each stop's call panel and display on
                its markers, at Kit's heights over its cab floor. Each
                stop's leaves slide along their own wall. The ride is a
                moving one (Kind Moving, The ride, above): the runtime
                glides the car straight between the two stops in
                Park.Ride with everyone aboard. With no park
                part in the place the bank stays off silently; with some
                found and one missing or found twice it warns and stays
                off. Offline test: studio/lifts/tests/parkgeometry.luau.
Local shuttle   Kit.Lifts.Shuttle registers NaraeShuttle in Kit.Lifts.Towers.
                Car N (NaraeCar) starts at W 보행로 WALK. Its only other
                stop is R 서버실 RACKS. The two lobbies, NaraeWalk and
                NaraeRacks, sit under Building.DataCentre.Lifts. This
                bank has its own dispatch, panels and floor keys. It
                takes no NPC tickets and adds no house or staff stops.
Tower banks     Lift banks above and below the street, declared
                by data: Tower records (ServerScriptService.DalbitLifts.
                LiftTowers, pure Luau: its header and types give the
                shape), from Kit.Lifts.Towers (the local shuttle) and,
                at server start, from the Seoul plan when
                ServerStorage.DalbitContext holds it (SeoulBanks): the
                towers' banks from SeoulPlan.Towers.Lifts
                (LiftTowerRows; L LOBBY, an optional terrace stop (its
                storey, 테라스 TERRACE) and the sky stop's storey
                (SkyFloor) on NEEDLE and SKY GATE, and SKY GATE's legs'
                stops (brief 64 item 21): each leg's door onto the park
                (LegPark1, LegPark2) and the six leg terraces
                (LegTerrace1 to LegTerrace6), each figure its storey;
                names in Kit.Lifts.TowerFloors by the stop's role: its
                row's role field, else its floor key. NEEDLE's sky stop
                reads 전망대 SKY DECK; SKY GATE's three park stops (its
                SkyFloor row, whose role is SkyGarden, and LegPark1 and
                LegPark2) read the Sky Garden's names, Kit.SkyGarden.Name)
                and the four lifts below the street from
                SeoulPlan.Below.LiftFields (LiftFields); the staff
                panel's B1 PIT stop on the pit floor is no lift's
                (Below.StaffStops, LiftFields.stops). The Seoul plan
                gives GUST no Lifts rows. Its passenger banks and local
                shuttle come from Kit. Each tower in the plan has a bank
                per lift wall its rows give: rows with no wall are its
                own bank, named for the tower; rows giving a wall are
                the bank <tower>_<wall> (SKY GATE's LegA on the study's
                -x leg, LegB on its +x leg, each its park stop and three
                terraces). A rider changes banks on foot at SKY GATE's
                park, from the core's sky deck to a leg's park stop. A
                tower's staff teleport chips are all its banks' stops
                under its heading, lowest first. On a tower of several
                banks every bank's directory plate lists all of the
                tower's stops, lowest first, each over the names of the
                bank that serves it (Kit.Lifts.TowerBanks, by the wall:
                Core for the tower's own bank, LegA, LegB); a wall with
                no names there keeps its bank, its plates listing their
                own floors, with a problem line. Each bank has floors of
                its own (each its level, lobby path, Korean and English
                names, the figure its displays, panels and HUD show, its
                counter number, framed doors or not, and a staff teleport
                point or none), one landing wall of doors, its cars'
                names and numbers, its home floor (where its cars start),
                its cab height and a directory plate or none. A tower
                bank may be turned with its tower: its frame (LiftFrame)
                is a turn, plan degrees counter-clockwise seen from
                above, about a plan pivot (a Seoul row's optional turn
                and pivot, given by all of a bank's rows alike or by
                none; one without the other refuses the bank, and so do
                rows of one bank apart in them). Every other plan number
                of the bank (its wall, doors, call panel, directory plate
                and staff teleports) is in the frame's local plan
                coordinates, the unturned layout across local plan x, and
                its world point is pivot + rotate(turn)(local - pivot); a
                bank with no frame is unturned. Its cars and landings are
                built as laid out and each turned about the pivot before
                it is parented, its leaves' slides turned with them; its
                lobbies' leaves, its exits and boarding spots are placed
                through the frame, a body's position is read back into it
                for who is aboard and the void net, and its teleport
                chips stand at the turned points. The same
                runtime runs it as Moonlight's banks: its cars, a landing
                on each of its floors with one call panel, a display and
                held strip per door and its plate, its lobbies' leaves
                tagged to its own cars; no NPC tickets ride it. Every
                bank's displays, panels and LEDs size their text for that
                bank's floors and car numbers alone (LiftGeometry.Served).
                A tower bank's floors never enter Kit.Lifts.Floors, so no
                NPC, food, house or Moonlight teleport code sees them; its
                keys, bank and car names are unique across every bank.
                LiftTowers.check validates the data against Moonlight's
                names (LiftTowers.Reserved) and Kit's clearances: a bank
                with a problem warns and stays off. At server start
                LiftBanks.towers starts each valid bank on its own
                lobbies under Workspace: one with a lobby missing warns
                and stays off. When the Building is missing or fewer
                than two house lobbies are available, the house banks
                stay off. Tower banks with their own lobbies can still
                run. Each tower names a staff teleport group
                (Kit.Lifts.TeleportGroup: Towers, Below; LiftTowers.groups
                and teleports). Offline tests: studio/lifts/tests/
                towers.luau, liftfields.luau, towerbanks.luau
                and liftframe.luau.
6a ticketsHouse NPC parties ride the same cars: Lifts.arrive(floor,
                n, timeout, from) and Lifts.depart(floor, n, timeout, to)
                give tickets with spots inside the car, clear of anyone
                already in it (Lifts.board), each deep enough that its
                straight way to the doorway's middle clears both jambs
                by the path agent's radius (Kit.Npc.AgentRadius; a
                passenger door's first row stands deeper than Step); a
                party's step through a doorway is a straight walk, never
                a planned path (the navmesh's world-square voxels close a
                5-wide lift door on a turned landing): ticket.stepOut(k)
                and stepIn(k) give guest k's floor points through the
                landing's frame, the doorway's middle on the cab's door
                line, the front row's middle (Lifts.through) and the k-th
                front point (Lifts.front). Life walks an arriving guest
                out that way before any want (LifeWalk.carOut), a
                boarding guest planned to its front point then straight
                in (LifeWalk.stepInto), and the street walks a handed
                guest's step out first (StreetGuests.stepOut); each leg
                is its own straight walk, taken only when a body's box
                passes it (NpcCast.stepClear), else the planned walk. Body boxes stand square to each lift floor
                frame (Kit.Npc.StandFrames: the Building's, and the G
                hall's over Kit.GroundHallRect). A party coming in from
                the street rides up from G and its car lands shut and stays
                shut (ticket.ready) while Life sets its guests in it,
                idling; ticket.open then holds Kit.Lifts.SettleHold more
                and opens, so no guest appears in an open car (b26-16; a
                car never opened opens anyway the ticket's timeout and
                SettleHold after it stood ready, or as the ticket ends).
                Until the car stands ready a player's hall call may take
                it (Dispatch's Players win); ticket.ready then waits for
                another car summoned the same way, within its timeout.
                It stays open until none of its guests is left in it
                (the ticket's aboard; the reservation's
                Kit.Lifts.OpenHold at most). A leaving one rides down to
                G, landing shut SettleHold past the move (as every ride
                carrying an NPC), and the doors hold until no NPC is left
                in the cab, Kit.Lifts.ExitHold at most; a guest still in
                the car as they close is set out onto the landing in
                front of them.
                A leaving party's hold on the doors lasts
                Kit.Lifts.BoardHold at most, then they close with whoever
                is aboard and the rest take the next car. Every party
                leaving one floor the same way joins one call on one bank
                (its way toward to, else down, up on the lowest floor),
                and depart waits for that call's locked car only;
                Lifts.assignedCar(floor, dir) gives that car's number
                (its door is Lifts.doors' that index) or nil while none
                is assigned, for the parties' waiting spots (builder5's
                HouseRules.lobbySpots). A rider's floor or close request ends
                every NPC hold on its car at once (Dispatch.overrule), so
                a player never waits on NPCs. Every wait honours its
                timeout. Staff never use the passenger lifts.
                A rider ticket for a server travelling with a tray:
                Lifts.depart(floor, n, timeout, to, Service.Bank), floor
                and to both service floors, a call on the service bank
                toward to and the same ticket (holding, aboard, inDoor,
                release, gone, close, landed, exits, stepIn, stepOut), its
                spots behind the car's door at floor and its exits in
                front of the door at to, each floor's own face
                (Lifts.serviceDoors); the server steps in and out
                straight as the parties do (LifeWalkers.ride).
                The trays ride the same car meanwhile; assignedCar never
                answers for it.
Gates           See studio/lifts/tests/ for dispatch, HUD, service and
                liftfields coverage. The passenger and shuttle Play
                route is in docs/detail-notes/91-lifts-play.md.


23. THE GROUND DISTRICT (phases 5o and 5g)
------------------------------------------
The city round the towers' feet at GROUND_Z (-2000): the full ring, about
1,300 x 1,400 studs, dense and busy (brief 15 sections 1a to 1c), in the
quiet-future language of section 1: built-in materials, original names, no
brands, signs mostly unlit (brass letters, painted panels, fabric banners;
about one shop in four a warm backlit box at Kit.Glow), no neon, colour or
motion. Its ground level is finished to HWA's vocabulary (brief 17): built
pieces in two or three finishes with brass lines, joints on the house's
tile grid, hidden light.
Plan            studio/context/district_plan.py, the source of truth, prints
                its checks (footprints, setbacks, walkability, walkers,
                traffic, clearances, the ground, the places, the car kit,
                the keepers, the fall height, the street pieces) and
                exports DistrictPlan (generated). Heights are above the
                street; world Y = GROUND_Z + z. Plan in
                docs/context-captures/district/.
Streets         11 original streets (Dalbit-daero, the 76-wide boulevard
                south of Moonlight's plaza, and ten ro and gil), lanes 11
                wide, and Hanmadang-gil 한마당길, the Seoul stadium's service
                road (three legs, section 33); the boulevard runs on east of
                Saebyeok-gil to a dead end at x 1405, the stadium's entry
                plaza. Granite curbs with 24-radius fillets and flush
                aprons, crosswalks, medians.
Paving          Joints on the house's 8-stud tile grid (0.1 wide, README
                section 7), every second line a 1-stud band of the darker
                Paving, run from the lobby axis and the tower's south face;
                the plaza's and the sidewalks' joints are one helper
                (District's pavingLine), cut round pits, stairs, the pool
                and the pavilions.
Levels          The street (0); a sunken market (-14); a deck and bridges
                at +24 (a bus 11 plus 6 clear, a 3-stud sign band and 4 of
                structure) linking every near tower's base, with stairs and
                four escalators.
Plaza           Moonlight's plaza south of the G hall: the paving with a brass
                line on the lobby axis (LOBBY_AXIS, a clear straight walk
                from the boulevard to the doors) and the 달빛 MOONLIGHT
                wordmark inlaid in it just south of the canopy, upright to
                people walking north; six long dark-stone benches facing the pool
                and the axis; a dark-stone wayfinding totem with a brass
                cap and lettering by the transit stop.
Moon pool       The reflecting pool west of the axis (x -10 to 30, y -124
                to -56) with a brass rim line: a brass moon ring 18 across
                stands in it on the pool's own north-south centre line on
                a dark-stone plinth, facing the boulevard, a glow line on
                its inner face; stepping stones behind it, two seokdeung
                on the walks beside it, four clusters of lotus pads. Its
                reflection is built: a mirrored ring and plinth under the
                water in a BlackStone basin, seen through
                Context.Finish.GardenWater; the water slab collides.
Market          The sunken market is a pojangmacha street-food alley:
                canvas tent stalls in the existing fabric tones, low tables
                and stools filling the pit, brass on the coping, joints in
                the pit's paving; nine strings of warm bulbs from guard to
                guard over it (three lights a string) are its one visible
                light. Its fronts are small restaurants and food counters.
Decks           Edge beams with a recessed brass line, brass rings on the
                columns, guard posts, paving bands, mats at the stair
                heads, recessed glow strips in the soffits over the
                sidewalks, brass-on-dark-stone signs at the stair heads and
                bridge ends; benches and planters on the deck where its 12
                clear width stays beside them.
Buildings       Shophouse rows on the streets and alleys, back buildings,
                edge frontage on the ring's outer side, the market's
                fronts; the near towers' street lobby pavilions (E on its
                west face); Moonlight's G lobby hall (section 25) in the own
                tower's podium (one Persistent model). The near towers
                stand on a base course (Context.stack): a dark kick, two
                courses of dark-stone panels on the facade's member grid
                (the upper staggered), a recessed brass line and a
                slab-edge cap, stopping at the pavilions.
Shopfronts      Every front room behind the glass has a Charcoal ceiling
                with one recessed warm glow strip (no Light), a dark-stone
                sill, a bronze shade pocket in the head reveal, a
                threshold and door pulls, and one of six interiors in turn
                (shelves, counter, tables, cafe, salon, tailor). The fronts
                with cafe sets on the pavement (DistrictPlan.GROUND.street
                .cafes, 27, the plan's list) are cafes and food shops by
                name. A blank end wall closing a walkway's axis has a
                glass band, sill and mullions per upper storey. Blade
                signs' arms clear every storey's string course.
Pavilions       Each near tower's street lobby pavilion: planters with
                trees either side of the doors, a two-seat bench, a
                directory plate on the back wall (the tower's name over
                LIFTS, SKY LOBBY, PARKING), a door mat.
Shops           Seven enterable interiors: a convenience store, a tea shop,
                a noodle bar, a flower shop, a bookshop, a phone repair
                and the MOONLIGHT boutique, each with a keeper's spot
                behind its counter
                (DistrictPlan.KEEPERS, for 5o-peds' shopkeepers), a lit
                cove, ceiling services on a grid (sprinklers, detectors,
                speakers, diffusers), a tiled splashback or slats behind
                the counter, a door mat and goods two packs a cell; the
                noodle bar's hood matte black (Palette.Hood). The
                boutique (6c-design decision 27; DistrictPlan.BOUTIQUE,
                Shops' boutique) is the sunken market unit nearest the G
                hall door, with its lit blade and a lit fascia box 달빛
                over MOONLIGHT BOUTIQUE across the shopfront
                (Shops.fascia): black lacquer walls panelled by brass
                reveals, six lit wall vitrines (PIN, NECK, HEAD on the
                north wall, FACE, POCKET, HAND on the west), each sized
                to its slot's sold items two to a level (HAND's three on
                one level two tall) and centred on eye height, walnut
                backed, every item on a riser topped in oatmeal linen,
                the NECK items on a brass bust bar; the long low walnut
                display table edged in brass running north-south with
                the table flair on linen pads and steps in a row (PLATE,
                CUP, TONGS, CHOPSTICKS from the south); two smoked try-on
                mirrors (dark glass, Reflectance); the clerk's counter in
                the south-west corner; a brass wordmark under the back
                wall's cove, the cove's ceiling lined in brass. 16 lights, 3
                shadowed (a BoutiqueCase in each vitrine's head, a
                BoutiqueCaseDown over each vitrine's front, two
                BoutiqueDown over the table, the table's ShopCase, the
                cove). Its item places are empty anchors, one per sold
                item (Kit.Profile.Display), that DalbitProfile's
                Displays fills, and each vitrine and flair group has a
                SHOP prompt. The signs' lines follow the world-display
                spacing (Shops.signText, Kit.Profile.Display.Sign). The
                other shopfronts glazed and lit inside, not enterable.
G hall          The concourse in HWA's language: walnut panelling with
                skirting and crown up to the brass line, coves and ceiling
                services in the coffers, stone slab paving with a dark-
                stone runner edged in brass from the lift lobby to the
                doors (a clear aisle a stride either side), a door mat;
                water channels under the main hall's with stepping cubes
                and seokdeung; six planted trees, the two by the lounges
                maples; two lounge groups; a coffee counter with three
                stools and a painted menu (north-west alcove); a newsstand
                with a magazine wall and a stand of papers (north-east
                alcove); the concierge desk's props; the backlit hanji
                moon on the lift core's south face. G's lift lobby has
                Circulation.lobby's fittings (Block_DALBIT.CoreG
                .LobbyFittings) and the floor plate 거리 STREET.
Signals         Every corner signalled but Hanmadang-gil's two bends (no
                stop lines, crossings or signals there): a 60 s cycle,
                phases A and B for cars and a scramble P for walkers (walk
                12, the green walker flashing 6, all-red); lamps tagged and
                lit on the clients in Context.Finish's SignalRed,
                SignalAmber and SignalGreen; dark Water lenses as built.
Traffic         40 original 2100 EVs of six types (sedans, two-seaters,
                pods, robotaxis, vans and a 30-stud maeul bus) in five
                muted bodies (TaxiBody, CarGraphite, CarSilver,
                CarChampagne, CarMidnight) on 10 looping lanes, one
                schedule (1440 s); Traffic builds them parked, and
                CarMotion (RunContext Client) moves the cars near the
                camera and the signal lamps from the server clock by
                CarModel. Cars are decor: no collision, not structural.
Walkers         32 R15 pedestrians on 8 routes from 6a's system and their
                own street look pool of 32, the city mix and 8 night-out
                looks (5o-peds and 5q, b4): positions on the
                server, bodies within Kit.Streets.StreamRadius (1024,
                mirroring MOONLIGHT's StreamingTargetRadius) plus a margin of
                a player. They walk each leg of WALK.routes straight, so
                every solid footprint (the street pieces, the places'
                pieces, every deck column) keeps WALK_CLEAR
                (Kit.House.AgentRadius, 2) off every leg on its level
                and off the G hall door's exit line: district_plan.py's
                check_walk_clear. At a crossing's curb each body stands
                in a lane of its own (StreetRoute.lanes):
                Kit.Streets.LaneStep apart, centred on the crosswalk and
                Kit.Npc.AgentRadius plus a bollard's radius inside its
                edges, so no curb spot is by a bollard (DECISIONS 6a-33).
                A piece that gives up sets the body onto its end on the
                leg's centre line, where it walks the rest of that
                crossing; the warning gives the plan points (from, to,
                where it stood). On a direct leg (StreetRoute.direct: the
                plan's free width, WALK.routes[].free from district_plan
                .py's walk_free, at least 2 x (Kit.Npc.AgentRadius +
                StandRoom): the decks, the bridges, the wide footways) a
                piece that finds no path walks straight to its end
                instead (NpcWalk.walkTo's direct, counted as
                direct_street); it is reset only when stuck for
                StuckTime (DECISIONS 6a-34).
                The night's clubbers: the walkers
                Clubbers.isClubber picks at Kit.ClubLife.
                ClubberStreetShare wear the clubbers' looks and take
                bodies only from blue hour to dawn (NightCount's
                night, on SkySync's clock); at dawn one keeps its body till it
                streams out of view.
                Sky cars (brief 69 item 15; StreetDodge and
                StreetDodgePass, Kit.Streets.SkyCarDodge): a walker steps
                aside from a sky car moving low over its way and routes
                round a still one.
Street life     (brief 34; ServerScriptService.DalbitStreets: StreetLifeConfig,
                StreetActs and StreetRain pure; StreetProps, StreetUmbrellas
                and StreetPerformers.) In rain (the sky's RainLevel at or
                over StreetLifeConfig.Rain.WetFrom) an even share of the
                walkers (Rain.Share) open a part-built umbrella and walk
                with it, and the rest hurry with a hand over the head
                (Rain.Hurry); the umbrellas go when it stops. The rain
                itself is section 13. A busker with an acoustic guitar
                stands at plan (17, -47) on the moon pool's north stone
                strip, between two street trees, facing the moon ring; it
                has a body only from dusk to late night, strums while its
                root part's attribute Playing is true, and that part
                carries the tag DalbitBusker (StreetNames), which the
                guitar's sound finds (section 14); passing walkers
                sometimes stop to watch. A vendor stands behind the counter
                of market stall 4 (HOTTEOK) with a spatula and food on the
                griddle; while a player is near it now and then flips a
                piece with a sizzle and calls out a line as a chat bubble
                (StreetLifeConfig.Vendor). An animation not uploaded
                (id 0) leaves the plain walk or stand, the props still
                shown.
Furniture       StreetKit (studio/context/StreetKit.luau) builds every
                street piece; the plan places them: 428 slim bronze street
                lamps with a flush hidden-light head and 29 seokdeung
                lanterns on stone pedestals (Hall.seokdeung) on the plaza,
                the G forecourt and the boulevard, one light each
                (StreetLamp, on from blue hour: Kit dayNight); slatted
                benches with Seats, bins, bollards, planters, the house
                tree in framed grates along the streets, Korean maples
                (Context.maple, MapleRed) in troughs and on the
                boulevard's medians; street life where a walker's width
                stays beside it: cafe sets, bike racks with bikes, A-frame
                menu boards, produce crates, potted plants, delivery
                carts. The transit stop, signals' poles; uprights at
                street level collide.
Sound           DistrictSound: traffic and walla cells and a crossing per
                signalled node; StreetSound (RunContext Client) the cars'
                hum and the walk beeps (section 14).
Streaming       Workspace.DalbitDistrict: one Atomic model per block, edge
                side, street, node, deck span and stair, Traffic and the
                sound models Atomic, the ground plates in one Default model,
                the podium Persistent; chunks of at most about 1,000 parts.
Lock            Walkable and fixed pieces structural (slabs, curbs, decks,
                stairs, buildings' shells and signs, the shops' interior
                shells, tree grates); furniture, lamps, signal lenses,
                light boxes, open leaves and cars not.
Counts          In MOONLIGHT (main f5de827): 103,260 parts, 484 lights,
                65,201 structural (all locked), 570 seats, 63 audio
                players; the locks gate PASS. The base course's parts are
                the Context's. No snapshot rows or .sums for the district.
                Captures: docs/context-captures/5g-ground/.
                Moonlight's G entrance is one clear 24-stud opening
                (DECISIONS 5o-31).


24. FLOOR 181 AND THE OLD SLOT: CLOSED SKY STOREYS (briefs 67, 81)
------------------------------------------------------------------
The own tower has three junction storeys, each built by ContextJunction:
JunctionBelow, JunctionMid in MOONLIGHT's old slot (Plan.Z_DECK_BOT to
Z_DECK_TOP, one storey tall, meeting the Below and Above segments face to
face) and JunctionAbove at floor 181. JunctionMid is the same storey as
JunctionAbove, closed and out of reach, with its trees and benches placed
from a Random of its own on Kit.OwnTower.MidSeed, so the storeys do not read
as copies; the slot holds nothing else.
JunctionAbove at floor 181 is the own tower's upper sky storey, built as
JunctionBelow is (ContextOwnTower through ContextJunction, green): its
decks and columns, a glass balustrade with a brass rail, a glass room with
a lit ceiling, its core and tables, and a lawn with trees and benches. It is
seen from outside only: no lift stops there and none of it collides (no
reach, section 26). Its trees draw from a Random of their own on
ContextPlan OWN.seed, so the own tower's shared stream is not drawn from.
The Sky Garden on floor 181 is retired: Build5o has no garden kind, the
context build makes no SkyGarden, and a context swap sends any SkyGarden
left in the live context to the backup with the rest. The garden's runtime is
SKY GATE's park's, read from the park's page (ServerStorage.DalbitContext
.SkyGateParkPlan, on the park's own FRAME; docs/detail-notes/67/sky-garden-move.md): the jeongja is the
park's, served by the tea attendant at the park's tea kiosk (a staff site,
Kit.Npc.ParkSite; DalbitNpcs' Life) over the stepping stones by
JeongjaRoute's way (Bars' FoodBus.setRoute on the site); the SkyGarden area
(ProfileAreas) is the page's BOX and the weather's two hum points its HUM
(section 14); the park's sound is SkyGateParkSound, which Build5o.context
builds (section 14); the updraft's park edges are the page's EDGES, live while
Kit.Updraft.OwnerPark is built (section 32). Without the page each of them
warns and does nothing. The ceiling's night glow runs on SKY GATE's
painting: the Seoul build clones SkyCeilingQueue and SkyCeilingGlow
(SeoulNames' Scripts row SkyGlow) into the painting's glow Model,
SkyCeiling, which carries Kit.SkyArt's values (section 27).
Kept for the park: SkyGardenPlan and SkyCeilingPlan (generated by
skygarden_plan.py and skyceiling_plan.py; the Rust crate reads them),
SkyCeilingGlow and SkyCeilingQueue, Kit.SkyGarden.Name (the jeongja's MENU
title), Kit.SkyArt and the garden's Kit.Light and Kit.Sound entries.
Offline test: python3 studio/gates/tests/build_mock_test.py (the context
build makes no SkyGarden; JunctionAbove and JunctionMid hold the full
storey's pieces, none colliding; the park's sound is built from the page's stand-in).


25. HOUSE FLOORS AND LANDINGS (briefs 15, 66, 91, 93)
-----------------------------------------------------
Kit.Lifts.Floors supplies the display names and lobby paths.
  G    거리 STREET       the street lobby, counted as GroundN and shown
                        as G. With Kit.Arrival set to Gust the lobby is
                        Dalbit.GroundHall.CoreG.LiftLobby in Workspace.
  150  아래층 LOWER       HWA lower, UMBRA and ECLIPSE (Plan.Z_LOWER).
                        Lobby: the Building's Core.CoreLower.LiftLobby.
  151  달빛 MOONLIGHT    the spawn floor and passenger cars' home
                        (Plan.Z_MAIN). Lobby: Core.CoreMain.LiftLobby.
  152  나래 NARAE        the suspended walk at Kit.DataCentre.WalkY.
                        Lobby: DataCentre.Lifts.NaraeCore.LiftLobby.
  167  Private Residence 1
                        The landing above the residential floor (section 37).
                        Kit.Lifts.Residence counts the rise from MOONLIGHT
                        to this landing in house storeys, rounded to the
                        nearest floor. Both house banks serve it.
Floor 181 (JunctionAbove) is a closed sky storey with no landing (section 24).
A lobby path resolves under Workspace.Dalbit.Building, else under
Workspace. At server start LiftBanks.moonFloors skips closed floors and
missing lobbies. Lifts.start needs at least two available house floors.
The passenger cars can serve the remaining floors without 152. The
kitchen bank needs both its own stops. Tower banks, including the local
shuttle, check their own lobbies independently (section 22).
Fall height     Workspace.FallenPartsDestroyHeight is ContextPlan.FALL_Z
                (Build5o.settings sets it), FALL_MARGIN under the ground:
                under the Seoul 2100 stadium's lower technical level with
                two floor modules to spare, and under the district's
                lowest part (district_plan.py check F), so a player at
                the street or the stadium is never removed. A player in a
                lift shaft's void is set out on the nearest live floor
                first (section 22, Void net), and one who falls from a fall
                edge is carried back by the updraft's net long before
                (section 32).


26. THE REACH BAND (phase 5o)
-----------------------------
The context was all decor (no collision). Where the district brings
players to a tower, its parts collide: every part of a tower or the own tower
whose lowest point lies below GROUND_Z plus
DistrictPlan.REACH (the deck at +24, a body AVATAR_H and a jump of 7.2:
about 36.7 above the street) gets CanCollide on (Context's reach; CanTouch
and CastShadow unchanged). A part spanning the band (a tower's lowest glass
mass) collides over its whole height, as the facade's face. Nothing of
JunctionAbove (floor 181, section 24) collides.


27. THE SKY GARDEN'S CEILING ART (phase 5g; brief 16)
-----------------------------------------------------
The lit painting of Kit.SkyArt and SkyCeilingPlan (section 24): a Korean ink
landscape (sansuhwa) after Jeong Seon's Geumgang jeondo, the
pale granite fingers against the dark earth half, Birobong as Inwang
jesaekdo's dark rock with the moon (달빛) over it, mist, pines, a pavilion
and a red seal; research and sources in docs/detail-notes/5g/
ink-research.md; the user's reference is reference-images/sky-garden-lit-
ceiling-art.png. Nothing in studio/context builds it: the painting is SKY
GATE's lintel ceiling, an element of the Rust crate (tools/rs/
seoul-facades, game/ceiling.rs), and the night glow below runs on it: the
Seoul build clones SkyCeilingQueue and SkyCeilingGlow (SeoulNames' Scripts
row SkyGlow) into its glow Model, SkyCeiling, which carries Kit.SkyArt's
values. The rest of this section is the painting's design and the glow's
behaviour.
Exception       The user's (2026-10-30), for this ceiling only: tiles in
                many colours, Neon at night only (matte by day), against
                section 1's no-neon and section 9's one-warm-colour rules.
                Nowhere else.
Image           The study's painting (tools/rs/seoul-facades,
                study/ceiling.rs): a 240 x 240 grid of 1.3-stud tiles in
                the painting's 13-colour palette, from the study's
                run-length data, on one plane just under SKY GATE's lintel
                glass, matte by day (each colour's day swatch on
                Kit.SkyArt.DayMaterial). The tiles are built as rectangles
                of one colour within blocks, one element per block, each
                tile named by its colour's Kit.SkyArt role and tagged
                Kit.SkyArt.Tag; the seams are dark strips hung under them,
                darkening what lies over them by Kit.SkyArt.Seam's share,
                named and tagged so the glow recolours them too.
                Decisions: DECISIONS 5g-a to 5g-m.
Plan            studio/context/skyceiling_plan.py paints the 1-stud grid
                (palette Kit.SkyArt), prints its checks (tone steps, the
                cut-outs, the paper share, the export's cover) and writes
                SkyCeilingPlan (generated): the tiles as greedy rectangles of
                one colour split at the 10-stud panel grid, the seams, the
                cut-outs (the core and the eight junction columns with
                their rings), the collars and the spill points.
Light           The spill (the user: "soft colour spill on the deck, pool
                and guards"; brief 67, the user's answer 3: hidden tinted
                lights): a hidden carrier (invisible, not colliding, no
                shadow) at each of the park page's nine spill points, each
                with a Kit.Light.SkySpill spot straight down, tinted with
                the night panel. Each hangs Kit.Detail.SKY_SPILL_REACH of
                its light's Range over the park's floor (the park frame's
                plan z 0), under the painting's lowest tile, so the Range
                reaches the floor. The carriers are in the glow Model. Off
                as built.
Night glow      SkyCeilingGlow (RunContext Client), cloned with its
                recolour queue, SkyCeilingQueue, into the painting's glow
                Model, SkyCeiling, in SKY GATE's container (the Seoul
                build's Scripts row SkyGlow; the Model holds every block,
                the seams and the spill carriers, and Kit.SkyArt's values
                are its attributes, the lists joined by ListSeparator). By day
                the tiles show their day colours, matte: an unlit ink
                painting; the spill is off. From WakeAt (the garden
                lights' hour, DayNight's) it wakes over RampS seconds: the
                NightNeon roles (Paper, Ink4 to Ink6, Seam, Indigo, Halo,
                Moon, Seal, Ochre, Pavilion) turn Neon (NightMaterial) and
                Ink1 to Ink3 stay matte, near-black ink, for contrast;
                every colour ramps to its night colour and the spill comes
                on. At WakeAt's dawn mirror it sleeps back, to the day
                colours and SmoothPlastic as the ramp ends. Neon at the
                full colour blows the ceiling out to white (b2's Play
                look), so every night colour is times NightScale, the
                emissive calibration (its value and why: Kit.SkyArt),
                the moon's times MoonScale, the brightest tile, and its
                halo's times HaloScale, between the two, so the ring
                glows as a band and the disc stands out of it. The night
                paper drifts on the clock, Dusk to Deep at midnight to
                Predawn, times NightGain (each channel clamped); the inks
                are K over it,
                the indigo keeps its day ratio to it, the ochre and the
                pavilion hold, the moon and the seal take their night
                values, the halo and the seams follow it. Night rain
                (RainLevel) dims the glow and the spill by RainDim and
                softens the inks by RainSoft. Recolours per role only when
                a colour moves Recolour on a channel or its material
                changes: the role's tiles join the recolour queue (first
                in, first out by an explicit head and tail, never the
                length of a table whose front was drained; each tile in it
                once), at most Batch tiles a frame, material and colour
                in one pass. While it is awake the park's own lights
                (Kit.SkyArt.GardenLights' kinds outside the glow Model in
                SKY GATE's container: the park's bollards and uplights)
                ease to GardenDim of their built Brightness with
                the wake, so the ceiling leads; asleep, exactly as built.
                DayNight only switches them on and off, the glow only
                scales their Brightness.

28. PHOTO MODE (phase 5q; docs/prompts/18-qol.md item 4)
--------------------------------------------------------
A free camera for shots, every HUD hidden. Values in Kit.PhotoMode.
Scripts       ServerScriptService.DalbitPlayer.PhotoMode publishes
              ReplicatedStorage.DalbitPlayer.PhotoMode (Kit.PhotoMode, one
              attribute each). ReplicatedStorage.DalbitPlayer: PhotoCamera
              (RunContext Client: the disc, the overlay, the camera) and
              PhotoRules (pure Luau: the sphere clamp, the steps, the look,
              the tap and the restore bookkeeping) and PhotoHold (the HUD
              held off, by PlayerGui's and each gui's events, no per-frame
              scan). Names: PhotoNames. Offline tests:
              studio/player/tests/photo.luau.
On and off    P (Key; nothing else binds it) or the PHOTO disc, the top of
              the right-edge discs (Kit.Display.EdgeButtons, placed
              by EdgeSlot, section 29). Off: P again, the overlay's EXIT, a death, a
              respawn, boarding a lift (LiftCar set; it can't start in a
              car), or another script taking the camera (its CameraType
              changed) or a new CurrentCamera. The disc is an EdgeDisc
              (the camera icon, its hover label PHOTO). In a lift car it
              stays in place Unavailable (its ring and icon dimmed) and
              takes no press until the player leaves the car.
Hidden        Every ScreenGui and BillboardGui in PlayerGui that was on
              (the screen HUDs and the HUD's world markers: the party's
              YOUR TABLE, the seat labels), but its own and Keep's
              (TeleportFade, clear but for a fade; TouchGui, whose
              thumbstick flies the camera on a phone), and every core UI
              type; the proximity prompts (through PromptGate, the one writer of
              ProximityPromptService.Enabled, holding its PhotoMode reason). One
              added or turned on by its owner meanwhile is turned off
              again (its Enabled's signal) and counted with them; one that
              leaves PlayerGui is dropped. SurfaceGuis in PlayerGui and
              every gui in the Workspace stay: they are the scene. An
              owner that turns its own off while photo mode holds it
              follows Kit.PhotoMode.Attribute and puts it back when that
              clears (the sprint disc does).
Restored      Exactly what was recorded: those guis on, each core UI
              type as it was, the prompts, the mouse's behaviour and
              pointer, the root's Anchored, the jump, then the camera's
              FieldOfView, Focus, CFrame, CameraSubject and CameraType (last).
              Not the camera when another script took it; not its subject
              and view when the subject has left the game (a respawn).
Character     Still: its HumanoidRootPart anchored locally (the client
              owns its character, so everyone sees it hold; its Anchored
              put back exactly) and the Humanoid's Jumping state off,
              which also hides the touch jump button.
Camera        Scriptable, set each frame at RenderPriority.Camera +
              RenderAfter (2), after the lift rumble and ECLIPSE's shake
              (+1), so a shot holds still. It starts where the camera was,
              at its FieldOfView clamped to 20..90. It flies level along the
              Humanoid's MoveDirection (whatever control system runs: WASD,
              a gamepad's left stick, the touch thumbstick, each relative
              to this camera; it holds while the root is anchored) at 8
              studs/s (Z and X, or the overlay, step it by 2 over 2..24);
              E and Q (a gamepad's R1 and L1, the touch UP and
              DOWN) fly straight up and down. A drag on empty screen (mouse,
              either button, or one finger) or a right stick turns it, the
              rates scaled by the FieldOfView, the pitch within 80 degrees.
              The wheel or the overlay steps the FieldOfView by 5. It stays
              within 40 studs (Radius) of the HumanoidRootPart, read each
              frame. No collision.
Overlay       The HUD spec's panel 15 (docs/ui-spec/moonlight-hud), in the
              house UI kit (Kit.Display, English only) with the shared HUD
              components, every text through HudText. One plate in the
              Solid plate role (the palette's near-black PlateSolid, near
              opaque, CornerRadius corners) ScreenMargin under the top
              middle, SectionGap inside and between its rows: the controls
              row (EXIT as a cancel chip; SPEED and FOV each a group on the
              track fill holding its label, a minus chip, its value and a
              plus chip, the minus and plus HudIcons; vertical rules
              between), a rule, and the keyboard's hint in two lines of
              units ([WASD] FLY | [E][Q] UP DOWN | DRAG TO LOOK | WHEEL FOV,
              then [Z][X] SPEED | CLICK TO HIDE | [P] EXIT: key caps for the
              real keys from Kit.PhotoMode, gestures as words in Primary,
              actions in Secondary, a vertical rule between units). On a
              touch screen UP [E] over DOWN [Q] (168 px wide, FlyKeyWidth,
              each with its key's cap; lit while held) on a plate at the
              bottom right; on one without a keyboard the touch hint
              (TOUCH | DRAG TO LOOK | STICK TO FLY | TAP TO HIDE) on a plate
              under them replaces the keyboard's hint. Controls are 48 px
              tall (KeyHeight; minus and plus 48 px square) with their
              words at ControlTextSize; hints at LabelTextSize. The hint text and its marks are
              Kit.PhotoMode's (PhotoRules.hints parses them; the group
              places are PhotoRules.group's). A tap or click on empty screen hides or shows the
              overlay for a clean shot; the mouse pointer shows only with it.
Extras        PHOTO EXTRAS pass (brief 61 item 33; PhotoExtras and
              PhotoExtrasRules; values Kit.PhotoMode.Filters, Frames, Frame*,
              Stamp*). Two more rows in the top plate under the controls (the
              plate grows by PhotoRules.topHeight's extraRows): FILTER (FILM,
              NOIR, NEON NIGHT, WARM HANJI, CITY CYAN, SOFT GLOW) and FRAME
              (PHOTOCARD, FILMSTRIP, INSTANT, BLACK BORDER, then STAMP), HudChips
              chips lit when in use; a tap on the lit one turns it off. A
              filter is a ColorCorrectionEffect (plus a BloomEffect on NEON NIGHT
              and SOFT GLOW) under the client's camera, made on entering photo
              mode and destroyed on leaving; Lighting is untouched. A frame is
              Frames, UIStroke and UICorner in shares of the screen, and the
              stamp (the loading screen's 달빛 MOONLIGHT wordmark, read from
              Display's Loading Configuration) sits in the bottom right inside
              the frame's border; both live in a layer of photo mode's own
              ScreenGui outside the overlay, so they stay in the shot when the
              overlay or the HUD is hidden. All on the photographing client
              only. The rows need the pass: the player's Kit.PhotoMode.
              PassAttribute (set by the store, true) or the staff attribute;
              without it the chips are dimmed, a PHOTO EXTRAS chip shows the
              price (the PassRobux attribute PhotoMode.server publishes from
              Kit.Store when it exists) and a tap calls requestPass, which
              sends BuyRobux (Pass, Kit.PhotoMode.PassKey) through
              ProfileState.send: the MOON panel's one request queue and
              Request remote carry it (no second remote).
              PhotoMode.server publishes a table value (Filters, Frames) as a
              child Configuration. Offline test: tests/photo_extras.luau.

29. PLAYER SETTINGS (phase 5q; docs/prompts/18-qol.md item 1)
-------------------------------------------------------------
Each player's volumes for three groups (MUSIC, AMBIENCE, EFFECTS, 0 to 100
in steps of 5) and REDUCE MOTION, kept per player (Kit.Settings).
Scripts       ServerScriptService.DalbitPlayer: Sprint publishes
              ReplicatedStorage.DalbitPlayer.Config (Kit.Player) with its
              child Settings (Kit.Settings.Client) and Settings.Groups (the
              Mixer's groups by asset id); Settings keeps the store and the
              RemoteEvent ReplicatedStorage.DalbitPlayer.SettingsChange.
              ReplicatedStorage.DalbitPlayer: Settings (the gear and panel),
              Mixer (the volumes), Sprint (with the touch disc), and the
              modules SettingsRules (checks, store format, slider and
              layout arithmetic) and MixerGraph (the fader insertion).
              Offline tests: studio/player/tests/settings.luau.
Store         The DataStore DalbitSettings, key u<UserId>, the value
              { v = 1, music, ambience, effects, reduceMotion }. Loaded on
              joining (GetAsync, one retry 2 s later) into the player
              attributes Setting_Music, Setting_Ambience, Setting_Effects and
              Setting_ReduceMotion. A failed load (Studio without API
              access too) gives the defaults (every volume 1, reduce motion
              off) with one warning, and nothing is saved that session.
              Saved by UpdateAsync 10 s after a player's last change, on
              leaving and at shutdown. The same value holds one hidden flag
              per show venue (Kit.Settings.Client.Flags, section 30's
              flashing-lights notice), with no panel row.
Changes       SettingsChange (name, value): a known name, its type, a
              volume clamped to 0..1 and on its step; at most one applied
              each 0.25 s per player (a faster one waits for the gap, the
              latest wins). The panel applies a change locally at once (the
              attribute on the LocalPlayer) and sends it at that rate,
              always ending on its last value.
Panel         The gear disc (an EdgeDisc: HudIcons' gear, its hover label
              SETTINGS, lit while open, Unavailable until the player's
              settings arrive, then at rest) on the
              right edge at its place among the edge discs the player has
              (Kit.Display.EdgeButtons: first, so lowest in the column),
              placed by HudRailLayout (below).
              The panel (the HUD spec's panel 03, the
              shared HUD components) opens to its left: SETTINGS, three
              sliders (HudInputs.slider: drag or tap, snapping to the step,
              the readout as "80%"), a rule, then a switch row each for
              REDUCE MOTION and LEFT-HANDED (the label at the left,
              HudInputs.switch at the right); it scrolls when the screen is
              shorter than it.
Edge discs    HudRail mounts each control. HudHost gathers the requests,
              checks Kit.Display.EdgePresence and the open panel's cover,
              and gives HudRailLayout one snapshot. Only visible controls
              take a slot, in Kit.Display.EdgeButtons order from the
              bottom up. STAFF needs SkyStaff. DJ LINE appears in a music
              area off the decks. DECKS appears when the player owns a
              deck and the hall panel has no DECKS button of its own.
              The away timer joins the list while active.

              EdgeDiscRules.diameter caps ScreenDisc or ScreenCompactDisc
              at the scaled ButtonSize. Each hit box matches that diameter.
              HudRailLayout passes EdgeSlot the diameter and ScreenGap in
              device pixels. The gap stays fixed when controls come and go
              or the display changes. The column stays centred in the safe
              area and rises as a group to clear the touch jump button.
              Overflow continues down the next column to the left, then up
              the next, with the same gap between columns. HudHost publishes
              the jump box on the local player's EdgeJump attribute.
              One disc's panel is open at a time (photo mode counts as
              one): each client holds an EdgeSlot.panel, and the
              LocalPlayer attribute EdgeOpen (Kit.Display.
              EdgeOpenAttribute, set locally) names the open disc, so
              opening one closes the other; a disc toggles its own panel
              (no close buttons), and a disc that stops being present
              (STAFF revoked) closes its panel. The hall DJ panel takes
              part as Decks (MixPanelEdge over EdgeSlot.panel, with no
              presence-close, since its tabs layout hides the disc while
              open): taking a deck opens it and closes any other panel,
              losing the deck closes it, and its own close (B, or the
              disc) clears the attribute. The DJ panel keeps the rail
              clear (MixPanelFit: the rail's width, EdgeSlot.extent, and
              the device's safe insets). On a phone (the Tablet board's
              750 px panel no longer fits beside the rail: 844 x 390 and
              667 x 375) the open DJ panel takes the width inside the
              safe insets (the Tablet board's at 844 x 390, BPM and TEMPO
              in its header) and covers the rail: the LocalPlayer
              attribute EdgeCover (Kit.Display.EdgeCoverAttribute, set by
              the DJ panel's client) names Decks, every other disc hides
              (EdgeSlot.shows) and the panel's own DECKS disc closes it;
              they come back in their places when it closes. On desktop
              and tablet the whole rail stays beside the panel (brief 61
              item 158). The DJ LINE disc (the queue glyph, just above the
              gear and STAFF; brief 61 items 159 and 165) opens the DJ
              LINE panel (DjLine; section 35's DJ decks): ButtonGap left
              of the rail's leftmost column, level with its disc, raised
              to end ScreenMargin over the bottom and TargetSpacing over
              the jump button and RUN (MixLinePanelLayout, DjLineScreen).
              On a phone it covers the rail as the DJ panel does
              (EdgeCover names DjLine) and reaches the screen's middle, so
              the top-centre pills hide while any cover is set
              (TopStackRules.hidden). Its ring pulses while the line has
              news the player hasn't seen, until the panel opens. MOON
              (section 30) and PHOTO are always present, PHOTO at the top.
              Offline tests include studio/player/tests/hud_rail_layout.luau,
              edge.luau and dj_panel_clear.luau.
Volume        The Mixer, on each client: every Wire into an AudioEmitter
              or AudioDeviceOutput gets its source's group fader (a local
              AudioFader, one per source) between them, the Wire re-pointed
              locally (a client's change to a replicated Wire never
              replicates) and the source wired into the fader. The fader is
              last in the chain, after Playlists' track volumes, MusicRooms,
              the walla, rain and sizzle faders, and ClubRig's analyzer
              stays on the set's player. Groups: the playlist players
              (tagged DalbitMusic) and tracks are Music; anything in a
              model with a Humanoid (characters' sounds, NPC footsteps) and
              the sizzle, kitchen, lift dings, doors and the cars' hum and
              chime are Effects; the rest (walla, rain, wind, water, the
              street, the garden, the taxis) Ambience. Voice chat and the
              listener get no group fader. Legacy Sounds go in a local
              SoundGroup at the Effects volume. It follows instances as they
              stream in or are made on the client. A player's tag added or
              removed after its Wires arrived regroups its faders (the tag
              comes from Playlists once the zone's player is wired), so the
              Music slider reaches every music player in either order.
Tipsy muffle  The Mixer also starts TipsyMuffle (brief 37 answers 105 to
              115): only the tipsy player hears it, from MERRY stronger
              each level, with a soft echo at SPINNING. In front of each
              AudioDeviceOutput sits one local low-pass AudioFilter into an
              AudioEcho, and every Wire into the output is re-pointed to the
              filter: the listener's (every emitter, and voice chat on
              the audio API) and chains wired straight to an output (the
              thunder). The legacy SoundGroup (the bite and sip, the
              hiccup, character sounds) carries an EqualizerSoundEffect
              following the cutoff's slope and an EchoSoundEffect. Both
              echoes are a short slap: Kit.Food.Tipsy.Muffle.EchoDelay
              seconds between repeats and EchoFeedback fed back, set once
              when made; each frame sets only the wet level. Each change
              eases over Kit.Food.Tipsy.Muffle.Ease and breathes with the
              screen sway; REDUCE MOTION
              and photo mode clear it. Sober and settled, nothing runs per
              frame. Offline tests: studio/player/tests/tipsy_muffle*.luau.
Reduce motion LiftClient lays no ride rumble; ClubShake shakes nothing;
              ClubRig flashes nothing: the heads hold their wash through
              drops and under Strobe, the strobes stay dark (under Strobe a
              steady glow at ClubLife's CalmFlash, 0.15), the lasers and
              head beams rise over LaserFade and BeamEase, and a drop
              crossfades the wash's colour instead of cutting it. The
              MOON disc's ring holds lit instead of breathing. The
              updraft draws no streaks (its gust still sounds; section 32).
Touch sprint  On a touch screen whose last input was a touch, a RUN disc
              (the house icon disc, EdgeDisc: the run icon, no word, lit
              while on, Kit.Display.ButtonSize at the HUD scale) left of
              Roblox's jump button (0.2 of its size apart; Roblox's
              small-screen spot when there is no jump button) toggles sprint
              as Shift does; a respawn turns it off, and so does the disc
              hiding (the last input no longer a touch). Roblox's jump button
              stays as it is (brief 36 answer 11). The disc hides while a
              panel covers the rail (EdgeCover) and while the hall DJ panel
              is open (EdgeSlot.clear; brief 61 items 155.2 and 158). On
              touch HudHost publishes the jump button's box
              (EdgeJump, above) for the edge discs that stand over it. While
              a panel covers the rail on a phone (the DJ panel or the DJ LINE
              panel) the Humanoid's Jumping state is also off, which hides
              the jump button; the thumbstick stays.
Edge discs    EdgeDisc (ReplicatedStorage.DalbitPlayer) draws the HUD spec's
              icon disc for any client: glass, a ring, a drawn icon, the
              ring inside the disc's outer diameter. It lights while its panel
              is open (an accent colour for DANCE); on mouse hover at rest
              its label as a small pill RowGap left of it and a brighter
              ring (no label while lit, so it never covers the open
              panel); at rest a faint second ring breathing (BreathePeriod)
              or pulsing (PulsePeriod), still with REDUCE MOTION on. Rules in
              EdgeDiscRules; offline test studio/player/tests/edge_disc.luau.
House prompts HousePrompts (RunContext Client, ReplicatedStorage.DalbitPlayer)
              sets every ProximityPrompt in the Workspace that is in Roblox's
              default style to Style Custom on this client (at start and as
              each is added) and draws it in the HUD spec's look when shown:
              a glass pill on the prompt's part with a key cap (the key, or
              the gamepad button; TAP as a word on touch), the ActionText and
              the ObjectText under it, a fill across it while a hold runs. On
              touch or click the pill holds the prompt until that touch or
              button is released, on the pill or anywhere else. A prompt already
              Custom when found, or with the attribute PromptOff true, is left
              to its maker. Each prompt it takes carries the client-side
              attribute PromptHouse (true). One it can't draw (no part to
              stand on, no cap for the input, an error building the pill) is
              put back to Roblox's default style with PromptHouse false and
              one warning, so Roblox draws it: no prompt is left unseen.
              A prompt with the client-side attribute PromptPending true
              pulses the pending outline (HudPulse, Led, after PendingDelay;
              steady under REDUCE MOTION) on its pill until it goes false.
              Prompt makers change nothing. Rules in
              HousePromptRules; offline test
              studio/player/tests/house_prompts.luau.
Phone capture In Studio only, the LocalPlayer attribute ViewportOverride
              (Kit.Display.ViewportOverrideAttribute), a Vector3 (width px,
              height px, touch 1 or 0), makes the HUD lay out for that screen
              in its top-left corner (ReplicatedStorage.DalbitPlayer.
              HudViewport, whose header lists what it covers); outside Studio
              it is never read. House prompts read its height and touch for
              their touch and phone sizes; their width is the camera's (the
              real window's), as HudViewport has no width reading.

30. THE MOON PANEL (phase 6c1; brief 25 item 2 and Answers 1; brief 36)
-----------------------------------------------------------------------
The MOON disc's panel for every player: the player's MOON points, the shop,
what they own, their photocards, their stats and the server's events; and
the points toast. Values in Kit.MoonPanel (the panel), Kit.Events (its EVENTS
tab) and Kit.Profile.Client (the profile server's contract). Drawn in the HUD
spec's look (brief 36, docs/ui-spec/moonlight-hud panels 07, 08 and 16) with
the shared components (docs/detail-notes/36/hud-components.md: HudChips,
HudLines, HudTracks, HudIcons, EdgeDisc), each through MoonLook or a tab's
own seam (MoonAlbumParts), never drawn by the panel itself.
Scripts       ServerScriptService.DalbitPlayer: Moon publishes
              ReplicatedStorage.DalbitPlayer.Moon (Kit.MoonPanel) and Events
              publishes ReplicatedStorage.DalbitPlayer.Events (Kit.Events),
              one attribute each. ReplicatedStorage.DalbitPlayer: MoonHud
              (RunContext Client: the disc, the panel, the toast),
              MoonRules (pure Luau: numbers, State's and Config's
              decoding, the header, the tab track, the rows and their row
              actions, what the player may use, the album, the disc's look,
              the toast queue, the layout), MoonAlbumFace (the album's
              cards and HOLD as data), MoonToastRules (a toast's glyph),
              ProfileState (State's one listener, below) and EventsRules
              (the EVENTS tab's words). Offline tests:
              studio/player/tests/moon.luau, moon_album.luau,
              moon_toast.luau and events.luau.
Amounts       Every MOON amount on every screen (brief 61 item 171: the
              balance, prices, rewards, pay, toasts, confirms and the before
              and after) shows the coin, a round coin with a crescent, before
              its figure ([coin] 1,240, +[coin] 20), at the text's capital
              height on its baseline (Kit.Display.HudFontCapHeight), in the
              text's own colour; the shortfall reads SHORT [coin] 210 and a
              pack's line [coin] 1,500 +[coin] 150 BONUS; names and actions
              keep the word (the MOON panel, GET MOON, NEEDS MOON, pack names).
              A MOON toast shows no glyph of its own: the coin is its icon. The
              coin is the user's upload MoonCoin (Kit.Display.MoonCoinImage
              holds its id); with that value empty every amount reads with
              MOON written out. One component draws them all:
              ReplicatedStorage.DalbitPlayer.AmountRules (pure: an amount is
              a marked run inside a screen's words carrying both forms,
              AmountRules.amount; its layout claims the run's width at every
              text tier, each word's box its HudFontMetrics width at the
              drawn size in the house's whole-px rule (HudTypeRules.boxOf:
              up to the whole px and one px more), so the engine's text
              always fits it; the MOON tab track's and phone slot strip's
              words take the same rule) and Amount (the thin view: a run, or
              Amount.into on a text HudText made). No screen builds an amount by hand
              (studio/player/tests/amount_scan.sh); offline test
              studio/player/tests/amount.luau.
Profile       The profile server's ReplicatedStorage.DalbitProfile: Config
              (the catalogue and the star roster as JSON), State (the
              player's view as JSON: balance, owned with gift ribbons,
              equipped, album, statRows, saving, welcome, staff, passes,
              multiplier, moments, canGift, canGiftMoon), Toast
              (finished words) and Request (Kit.Profile.Actions: Buy, Gift,
              Equip, Hold, BuyRobux, FreeMoment, UnlockRole; sent in order, at most one each RequestGap; the
              server, ProfileRequests and DalbitShared.Limiter, drops any
              other action and applies at most one of an action per player
              each Kit.Profile.Client.ServerGap, a little under RequestGap
              for network jitter). None
              of it is waited on: until State arrives the header reads
              PROFILE UNAVAILABLE, the profile tabs are unavailable and
              EVENTS is shown, so the disc and its EVENTS tab work without the
              server. State has one listener on the client,
              ReplicatedStorage.DalbitPlayer.ProfileState (a ModuleScript):
              it decodes each State once (MoonRules.state) and offers the
              view, owns and playable (MoonRules.usable, playable), the
              price's words, a changed signal and openShop, to MoonHud,
              DanceHud and EmoteWheel; MoonHud wires Config, Toast and
              Request itself.
Disc          MOON, between EMOTE and PHOTO among the right-edge discs
              (Kit.Display.EdgeButtons' Moon, Kit.Profile.Client.EdgeName),
              always present (no EdgePresence entry). An EdgeDisc: the moon
              icon, MOON its hover label (mouse only). Placed by EdgeSlot as
              the others (section 29), at AnchorPoint (1, 0.5), Position
              (1, -inset, 0.5, -rise), its root sized in screen px to the
              slot (EdgeDisc scales its drawing to it). MoonRing sets its
              look (MoonRules.disc): lit while the panel is open; at rest it
              breathes (BreathePeriod); it pulses (PulsePeriod) while
              something is new: an event is on (SkySync's Event, or a
              venue's own: MoonVenueEvents, the stadium's) or the
              welcome runs (State's welcome, once a session, PulseBreaths
              (2) of Kit.Events' 3 s breaths). EdgeDisc holds it still with
              REDUCE MOTION on.
Open, close   The disc toggles the panel; there is no close key. It is one
              of the edge panels (EdgeSlot.panel, section 29), so another
              disc's panel or photo mode opening closes it.
Panel         One glass plate in the Panel plate role (CornerRadius),
              PanelWidth (384 px) wide, its right edge ButtonGap left of the disc and centred on it
              within ScreenMargin of the screen's top and bottom
              (SettingsRules.panel); PanelPadding inside (at the sides it
              is the header's, the edge line's and the body's own, so the
              scroll bar rides in that lane). The header stays: MOON at
              LabelTextSize and the balance's big figure at TitleTextSize
              (56 px, "1,240") on one baseline, SectionGap apart (PROFILE
              UNAVAILABLE in the figure's place until the first State); the
              warn icon (IconSize M, no words) at the row's right end while
              State says the profile isn't saving; then the tab track
              (HudTracks.tabs) SHOP, STORE, OWNED, ALBUM, STATS, GOALS and
              EVENTS (Kit.Profile.Client.Tabs), each shown only once a
              module has registered it with MoonTabs (the registry; MoonHud
              registers SHOP, STORE, OWNED, ALBUM, STATS and EVENTS, the
              goals' own client GOALS; the track is made anew on each
              registration), the shown tab selected, the profile tabs unavailable until a State
              arrives. Compact, the track is made anew with
              CompactTrackPadding (2) inside its CompactTrackLine (1 px)
              line and between its tabs (50 px tall; MoonLayout.trackSpacing,
              HudTracks.track's padding, gap and line; BC-MOON-22). The
              compact frame is the phone boards' CompactChrome (86 px:
              CompactPadding inside the edge, the 50 px header, one
              RowGap, no edge line), its content inset at every edge
              CompactPadding inside the ring (MoonLayout.inset: a 698 px
              panel's content 670 across), so a phone's body is 239 px at
              844 x 390 and 229 at 667 x 375 (brief 61 item 168). The
              compact panel's ring lies inside its rect (the boards'
              border), so flush with the topbar's inset it is never cut;
              the item pane's preview backing ring lies inside its box
              too, so no scroller's edge cuts it (PhoneItem).
              Compact, the header's regions are MoonLayout.headerFit's
              across the panel (board-check R3-1): SAVING OFF as the
              boards' Tag (its warn icon and its words) in its own slot;
              the tabs content-sized at CompactTabPaddingX (8) however
              narrow the room (the boards' 18 px text to text at
              667 x 375); a track wider than its region scrolls across
              inside it: the region (TrackRegion) draws the track's fill,
              line and round caps (TrackCap) and the tabs scroll bare in
              the clip inside its line (TrackWindow, TrackScroll, its
              canvas the model's width, ScrollFade (24 px) at its ends;
              MoonLayout.scrollTrack), so nothing overhangs the panel's
              edge and no end is cut flat. Each faded end cuts a tab's
              words by half the fade or more, so the next tab always
              shows cut (brief 61 item 196.1): the region is the room
              left, or the widest narrower one at which every tab can
              be shown so (MoonScrollRules.trackView, one width for every
              selected tab); it scrolls to show the selected tab whole
              and clear of the fades, the least that does, or the
              nearest that also cuts so (MoonScrollRules.trackScroll),
              again when the clip settles. A layout that turns the panel wide or
              compact, or moves the compact body to the other room
              (MoonPaneCompact.redraws), draws the tab anew. In Studio the LocalPlayer
              attribute MoonBalanceFixture (Kit.MoonPanel's
              BalanceFixtureAttribute, a whole MOON count) is the
              balance the panel shows, for captures (ProfileState,
              MoonRules.fixtureBalance; never read outside Studio, no
              DataStore write; brief 61 item 172).
              While the last input is a gamepad (MoonInput; BC-MOON-16)
              LB and RB key caps stand either side of the track and the
              preview's hint reads RS TURN and Y ON ME OR ON SHOW in place
              of DRAG TO TURN; LB and RB step through the tabs, B steps
              back or closes, Y toggles the preview's views. Under an edge line the tab's body scrolls when the
              screen cuts it short, its clip reaching a focus ring's
              reach (ButtonFocusGap and RingWidth) past its content,
              inside the panel's edge (MoonLayout.bodyEdge). Every MOON
              scroller (the body, SHOP's, OWNED's and STORE's grids) has
              the one bar (MoonFade.bar): ScrollBarWidth (2 px), Led at
              RingTransparency (.4), its right edge ScrollBarWidth in from
              its content box's right (MoonLayout.barInset; the boards'
              bar, 14 px in from a phone panel's ring), shown while it
              scrolls; on a phone each also fades into the glass over its
              bottom ScrollFade (24 px) while more lies under it
              (MoonLayout.scrollFade). A section title partly past the top or bottom
              edge of any scroller holding it (the body, SHOP's and
              OWNED's grids) shows nothing until it is whole in view
              (MoonHeadings, MoonScrollRules.headingShows): no title is
              cut through its letters. Sections SectionGap apart with a rule
              (HudLines.rule) across; headings Primary, a row's label
              Secondary, every value Primary. Every row action is a
              HudChips RowAction (RowActionWidth, 120 px) at its row's
              right end, so they form one column.
SHOP          The priced items by slot (an earned title isn't sold; the
              premium items sold for Robux, Catalogue.Sale.Robux, are listed
              beside the MOON ones with a Robux chip "R$ 49" (Kit.Store.Items)
              and BUY sends BuyRobux (Item, id); their GIFT shows only with
              the GIFT PASS held (State passes) or STAFF and the player's own
              gifting policy on (State canGift, Store.mayGift); the VIP set,
              Catalogue.Sale.Vip, is not here) as the
              2-column cards with turning 3D previews (brief 36 answer 17;
              ReplicatedStorage.DalbitFood.MenuCard), each its name, its
              price and OWNED or WORN when true; ring Lit while tapped,
              Disabled when it can be neither bought nor gifted. A tapped
              card opens its item as a highlight row (HudLines.highlight)
              under its slot's cards (MoonRules.opened): its name with its
              price lit (a tap closes it; OWNED as status text when owned);
              a rule; FOR YOU with BUY (OWNED as status when owned,
              unavailable when it can't be bought); FOR SOMEONE HERE with
              GIFT (lit while open, unavailable when it can't be given); for
              STAFF (State's staff: every sold item usable without buying)
              FOR STAFF with EQUIP, or WORN lit. For items priced in MOON,
              GIFT requires canGiftMoon. It is available in session-only
              play and off while saved gift payments are on hold. Losing
              it closes the picker or review. BUY remains separate.
              While GIFT is open: a
              rule, GIFT TO, then each other player in this server (display
              name as typed) with SEND, which sends the gift, or NO ONE
              ELSE HERE. A tap on a dimmed
              shop dance or emote (below) opens the panel on SHOP with that
              item tapped and its row scrolled to the top once the layout
              has settled (two frames alike, at most ScrollSettleFrames),
              from its place on the canvas, clamped to the canvas
              (MoonRules.scrollTo, .settled); with no State yet the panel
              opens on EVENTS, SHOP chosen for when one comes.
Shop dances   Decision 25. The shop's MOVE and EMOTE items stand outside the
and emotes    panel too: the dances among the free ones on their style's
              DANCE tab, after its own (Catalogue.Style, brief 25 answer 4
              "Mixed in by style": the club four on CLUB, the two kicks on
              HARD; EmoteList.shop checks each is a Kit.Emotes.DanceTabs
              key), the emotes on the emote wheel's page MOON
              (Kit.MoonPanel.EmotePage), each listed whether owned or not (the
              Emotes server adds them from the catalogue: EmoteList.shop,
              by Catalogue.Anims into Kit.ClubLife.Anim or
              Kit.Profile.Emotes; one not uploaded is left out). One the
              player may not use (not owned and not STAFF, or no State yet)
              shows dimmed, ring and words in the Disabled roles, with its
              price: on a DANCE chip after its name on one row, RowGap
              apart, the price at LabelTextSize (the chips as wide as the
              longest, MoonRules.pricedWidth); on a wheel chip under its
              name, a LabelTextSize line Unit below it (a round chip can't
              carry both on one row legibly); random mode passes it
              over, and a tap on it opens the MOON panel's SHOP at that item
              (ProfileState.openShop, answered by MoonHud through its
              EdgeSlot.panel, so the DANCE panel or the wheel closes). Each
              State redraws them, and one playing that the player can no
              longer use stops. A shop emote's or dance's first play waits
              for its animation (its track's Length, at most
              Kit.Emotes.LoadWait, DancePlay.loaded): the wheel plays an
              emote once it has arrived, so a once-off emote runs whole,
              and a dance is placed on its beat again once it has. The
              free dances and emotes work as ever
              with no profile server. The Emotes server doesn't check a
              reported shop dance against the profile (a dance plays on the
              client; the report only drives the pair and the glowsticks).
OWNED         The items the player may use by slot (owned, the VIP set
              while the VIP pass is held, or every sold item for STAFF), TITLE
              among them, each with its row action
              (MoonRules.ownedAction): WORN lit on what's worn (a tap takes
              it off), EQUIP on the rest (a tap wears it), none on a MOVE or
              EMOTE (played, never equipped); in the pane a GIFT FROM <NAME>
              tag pill (HudChips.tag) beside a gift's name. With nothing
              yet: NOTHING YET on its own line and OPEN SHOP (the PRIMARY)
              across under it, the panel sized to that (MoonTabs opts.now,
              MoonOwnedTab.sizingNow). Compact item tiles are
              CompactCardHeight (84) tall, but a phone's SHOP slot holds
              Cards PhoneCardHeight (128) tall, the picture
              (PhoneCardPicture, 64) above the name, two across with no
              heading (brief 61 item 195). Every card and tile is the
              house Card's glass (Led at TrackFillTransparency, the
              boards' .06) with its ring inside its box, so CardGap (8)
              shows whole between two rings; SHOP and OWNED's grids keep a
              CardGap spacer before each heading after the first (24 px
              from a section's last cards to the next heading). The slot
              index lane fades into the glass over its bottom IndexFade
              (48 px) while more slots lie under it, the compact slot
              strip over its ends StripFade (40 px) while more lies past
              them (MoonFade, MoonParts.fades; BC-MOON-18). The strip's
              slot Pills are each their words' measured width and
              ChipPaddingX (12) each side, TrackPadding (4) apart
              (MoonShopRules.stripPills; PhoneShop's 28 px text to text). A compact
              tile's name truncates RowGap before its NEW pill
              (MoonParts.tileNameRoom; board-check R3-2).
STORE         What MOONLIGHT sells for Robux (brief 61 item 15;
              MoonStoreTab, MoonStoreRules; Kit.Store): PASSES (VIP, DOUBLE
              MOON, GIFT PASS, PHOTO EXTRAS, BARTENDER, CHEF, DJ in
              Kit.Store.PassOrder), MOON PACKS (Kit.Store.PackOrder) and
              MOMENTS (DRONE SHOW, CONFETTI). Each row is one line, the name
              with its Robux chip ("R$ 499", Kit.MoonPanel.RobuxFormat) and
              its row action: OWNED while the pass is held (State passes), BUY
              otherwise; an entry with no product id yet is dimmed with no
              action. The description sits under the row in Secondary words,
              on one line, cut short at its end. A pack has a GIFT row (FOR SOMEONE HERE) (only with
              State's canGift) opening the same picker as SHOP's; MOMENTS
              shows NOW and NEXT from State's moments, FULL in place of BUY
              while the queue is full, BUY on the confetti and its VIP
              daily FREE row (FreeMoment) dimmed outside ECLIPSE (the local
              player's InEclipse attribute, a hint: the server checks).
              BUY sends BuyRobux (kind, key, recipient?) through the panel's
              request queue.
              The item pane (brief 61 items 170, 175 to 177, 179 and 184;
              the item states of the boards Shop, PhoneItem, PhoneShort and
              Tablet): a Fusion tree (MoonItemPane) of the house components
              only, HudPane holding HudPaneHeader, the preview slot,
              HudPriceBlock and HudActionStack, driven by one state object,
              MoonItemPaneView's view of MoonPaneRules' machine. Wide it is a
              Tall pane on its own plate, PaneWidth (320) by its one height
              (484), at the right edge of SHOP's pane lane; compact (phones,
              the small tablet) a Compact pane in the panel's body, its
              header over the preview and a StackWidth column (212 tall),
              with BACK in the header. Every state keeps the one height
              (MoonItemPaneRules, HudPaneRules.plan). The header: the name
              (wrapped in its 44, cut past two lines) and the slot word, or
              the spend's question (BUY <NAME>?, GIFT TO <NAME>? with the
              @username). The PriceBlock: the price and one META line (NEED,
              LEFT, YOU HAVE or BECOMES with an amount, or OWNED, WORN,
              FULL). The stack's two slots: the main action or a Notice on
              top (BUY, GET MOON, EQUIP, WORN, BUY R$ n, NOT ON SALE YET,
              BOUGHT, DIDN'T GO THROUGH, SENT TO, <NAME> LEFT), GIFT or its
              stand-in under it (VIEW PASS, TRY AGAIN, PICK AGAIN, a
              moment's FREE); confirms are CANCEL | CONFIRM halves with no
              amount on CONFIRM; staff get EQUIP over BUY | GIFT. GIFT TO
              lists ListRows in the preview's place (pick one, then SEND);
              a moment's queue stands there too. On the preview: the views'
              track at its foot, a gift's GIFT FROM tag (MoonPaneChrome),
              or STORE's VIP pieces or photo filters (MoonPaneExtras). On
              the Tablet the open item's slot (its heading and tiles) stays
              under the pane (MoonPaneCompact.room). ALBUM's cards fill from
              the heading's left edge.
GOALS         The goals' own client registers it (MoonGoalsTab, MoonGoalsGrid;
              the accepted Tabs board and PhoneGoals): wide, across the whole
              panel (1168), two equal columns BlockGap apart with no divider
              (TONIGHT and THIS WEEK; FIRST NIGHT, NIGHTS OUT and BRING A
              FRIEND); compact, one column, each group the panel's width
              (item 191.6). Each section is a TITLE row (its all-done bonus
              in META ending at the action column), RowGap, then its rows,
              sections BlockGap apart. Every row is a flush HudList action
              row, 44 tall and RowGap apart (one pitch, with or without a
              button): the goal's words (VALUE, a tier down before they
              cut), then columns SectionGap apart, each as wide as its
              group's widest value: the count (META), its MOON (+[coin] N, a
              META amount) and the action column (RowActionWidth): SWAP /
              INVITE as a SECONDARY, or DONE in META with the words at Rest.
              The layout is MoonTabFit's model (no measuring of the
              drawing). While the compact panel is open on a
              phone the touch RUN disc hides where its box meets it
              (EdgeBox.clearOf), and the hotbar hides where no room is
              left beside it (HotbarRules.visible's covered; board-check
              R3-7); the rail's discs stay beside it.
              TONIGHT uses the same choices for a draw, SWAP and both
              alternatives. NIGHT leaves out TAKE A PHOTO and offers GIFT
              SOMEONE only when players can give MOON-priced items. MEET
              A STAR always has an alternative. An unavailable unfinished
              NIGHT goal gets a replacement without spending the free SWAP.
              FEED A PLAYER is for SERVER, LOWER SERVER and RUNNER. The
              worker must deliver a kitchen order to another player seated
              at the grill table. Every tray must put food on the table.
              Only the worker advances the goal. TEAM pay is unchanged.
Worn items    Decision 25, 6a-14. An equipped PIN, NECK, HEAD, FACE, POCKET
and flair     or HAND item is built from Parts (built-in materials; its
              uploaded meshes instead once an item's ids are set, section 34) and
              welded to the character's R15 part, one Model per slot named
              Profile_<SLOT> under the character, by the profile server
              (ReplicatedStorage.DalbitProfile.ProfileParts, from
              Catalogue.PartSlots and Catalogue.Parts, finishes in
              Kit.Profile.Finish): massless, no collision; HAND items in the
              left hand (the right holds food). Rebuilt on a change, on
              respawn and once the appearance loads. HEAD items stay under
              the title; a larger head's lifts it. The equipped CHOPSTICKS,
              CUP and PLATE go to the food's Setting (Setting.equip, keyed
              Chopsticks, Cup, Plate), which writes each as the FlairId of
              the owner's Utensils, SojuGlass and Plate entries; the
              CHOPSTICKS also dress the seated CHOPSTICKS Tool and every
              pair a held food rides on (HeldTools). Each client's TableDetail wears that id in place of
              the house piece through the builders ProfileFlair registers
              (ProfileParts.flair, pivoted onto the house piece; a cup's
              Liquid filled by the house's pour): ProfileFlairClient on each
              client, the profile server on the server's (a held copy). The
              clients read the catalogue as ReplicatedStorage.DalbitShared.
              Catalogue. A hooked 6b module lacking a function the profile
              server needs is warned once and left out. Offline tests:
              ReplicatedStorage/DalbitProfile/tests/parts.luau.
Items on show Decision 27. Empty Attachments tagged
              Kit.Profile.Display.AnchorTag mark where items stand: the
              boutique's (Shops' boutique: each wall vitrine's levels, each
              flair group's tray, by Slot and Index) and the 151 lift hall
              vitrine's six (Circulation's vitrine, by Index). The server's
              Displays (ServerScriptService.DalbitProfile) builds each
              item unattached (ProfileParts.display; a NECK item on its
              slot's brass bust bar, Catalogue.PartSlots' stand), anchored,
              pivoted on its anchor and scaled to fill Fill of its anchor's
              Room, up
              to MaxScale times life size or down as far as it must:
              a boutique slot's priced items in catalogue order, and the
              vitrine's six featured items of the UTC day
              (DisplayRules.featured, the DAILY rule's day, so every server
              shows the same six; SkySync's NightCount is per server). The
              prompts tagged PromptTag (SHOP) open the MOON panel's SHOP at
              their item (MoonHud, ProfileState.openShop). Offline tests:
              ReplicatedStorage/DalbitProfile/tests/display.luau,
              studio/context/tests/boutique.sh.
ALBUM         The star roster's cards in a grid AlbumColumns (3) across,
              centred, CardAspect (4:3) tall, keeping their current words
              (brief 36 answer 11: no new art): the stars without a group by
              name, then each group's members as a set under its name with
              how many are held (2 OF 5, Secondary). A collected card face
              up shows the star mark and its name over its group, and flips
              on a tap to its back: the full Lit ring, the crescent over
              COLLECTED and its day (UTC); a missing one is its faint ring
              round "?" (MoonAlbumFace; MissingGlyphSize 28 px, Disabled).
              Under the grid HOLD alone and full
              width (a Footer action; answer 10), for the tapped card: lit
              while the character holds it, a tap putting it away;
              unavailable with no collected card tapped.
VISIT         Each area once ever (Kit.Profile.VisitAreas; ProfileAreas' boxes):
              the Stadium area is the plan's venue zone (Production.Spots.Zone),
              tried before the Street. Its toast is VISIT and its points; each
              counts in VENUES VISITED.
STATS         State's statRows, one group per stat group under its TITLE (AT
              THE TABLE, ON SHIFT, OUT AND ABOUT), SectionGap, then flush
              HudList fact rows ValueRowHeight tall and RowGap apart (a 28
              pitch), the label META at Rest and the number VALUE; numbers
              grouped ("1,240"), UMBRA FOUND as YES or NO. STATS and EVENTS
              are fact tabs (MoonFactTab over MoonContentRules' groups,
              placed by MoonTabFit): wide, the panel's floor width (the
              wider of HeaderMinWidth, 880, and the header), the groups its
              equal columns BlockGap apart with no divider; compact, the
              phone boards' columns (MoonContentRules.Compact: AT THE TABLE
              over OUT AND ABOUT, then ON SHIFT; EVENT over SCHEDULE, then
              SERVER), one column where a group outgrows its column.
              Compact, STATS, EVENTS and GOALS place their content
              SectionGap clear of the body's right (MoonTabFit.clearRoom;
              the phone boards' padding-right), between the content and the
              scroll bar or panel edge.
EVENTS        EVENT: ON or OFF on its title as a Tag; while
              on, STARTED BY AUTOMATIC (SkySync's EventLocked: the event
              night's own) or STAFF (Event without the lock), and ENDS with
              AT DAWN or UNTIL STAFF END IT. A venue's own event
              (MoonVenueEvents: Kit.ShowCrowd's ownEvent, the stadium's) also
              turns the state ON, STAFF and UNTIL STAFF END IT with the
              house's off, and shows a row while on: its label over ON.
              SCHEDULE: EVERY 3 NIGHTS on the heading (EventNights'
              Cadence); then the next ScheduleCount (3) event nights, each
              its number (NIGHT 6) and when: TONIGHT (that label at full),
              TOMORROW or IN n NIGHTS.
              SERVER: PLAYERS (the players in this server), TIME
              (Lighting.ClockTime as HH:MM; SkyCycle sets it, so it shows a
              staff cue's hour), WEATHER (RAIN while RainLevel is over 0,
              else CLEAR) and CROWD (ReplicatedStorage.DalbitNpcs.Crowd's
              Level, NORMAL while it is absent).
              While shown it updates every Refresh (0.5 s) and at once when
              SkySync's Event, EventLocked or night count or a venue's own
              event changes: in place while its placement holds, else drawn
              anew.
Schedule      This server's own night count, the server's: SkySync's
              NightCount (EventNights' CountAttribute: the nights the sky
              has entered, 0 before its first dusk) and NightDark
              (DarkAttribute: true while the count's place is dark). Tonight
              is the night under way while dark, the next one (NightCount +
              1) by day; an event night is one that Cadence divides, never
              0. So a plain staff hold freezes the schedule, a staff event
              runs it on the clock, and a jump forward through a dusk moves
              it on, as it does the event nights. The tab adds no server
              state.
Toast         Each Toast ("+20 MOON MEAL", "GIFT FROM <NAME>", the name in
              its own case; a grant's or debit's MOON drawn as an amount,
              +[coin] 20 MEAL, MoonToastRules.amountWords) shows as a
              HudChips pill at PillSize Toast (PillToastHeight, 36 px, no
              ring: never a button) with its glyph (MoonToastRules, from
              Kit.Profile's formats: a gift the gift glyph; a MOON grant or
              debit none, its coin the only icon; other words such as the
              food loop's notices none),
              ScreenMargin under the top bar,
              centred on the screen or, while the MOON panel is open, in
              the strip left of it, fading in and out
              over ToastFade (the staff banner's 1 s) and shown
              ToastSeconds (3 s); one at a time in order, and none while
              the staff's banner holds the top of the screen.
Flashing      FlashNotice (wired by MoonHud; rule in FlashNoticeRules, tests
lights        studio/player/tests/flash_notice.luau) shows
notice        Kit.Settings.FlashNotice.Words through the same pill and
              queue on one row, no icon (TightWords where Words' measured
              pill exceeds the screen or the strip left of the open MOON
              panel, at Kit.Display's Label text size where only that
              fits), for its own
              Seconds, on a player's first entry
              to each show venue (ECLIPSE, the stadium), read from the
              LocalPlayer's VenueHere attribute. Skipped and not marked while
              REDUCE MOTION is on, so a later entry with it off still shows
              it. While no form fits beside the open panel it holds,
              unmarked, until the panel closes; a panel opening over a shown
              notice swaps or hides it. No form fitting a screen with no
              panel, even at the Label size, shows TightWords at the Label size
              past the margins with a warning. It waits for the player's settings
              to load. Once the pill has been in view for the toast's
              ToastSeconds in all, it marks the venue's hidden flag through
              SettingsChange (a flag's known name, only true; section 29's
              store). A notice queued, dropped or hidden before that stays
              unmarked and shows again. A failed load or save may show it
              again in a later session.
31. THE FOOD LOOP (phase 6b1; brief 22; docs/detail-notes/6b-design.md)
-----------------------------------------------------------------------
The runtime contract every 6b and 6c builder builds against is
docs/detail-notes/6b/interfaces.md; values are Kit.Food (Grill, Kitchen,
Models, Menu, Table, Eat), Kit.Grills (the grill names) and Kit.Npc's food
entries.
Grills       ServerScriptService.DalbitFood.Tables tags an invisible Part
             DalbitGrill at each grill table (from its SizzleAt) and reads
             the trench's sections (Communal_1 to 11, built by Build); each
             has a GrillKey, a GrillSize (Kit.Food.Grill.Capacity) and its
             seats. The grill is a shared pure model (ReplicatedStorage.
             DalbitFood.Grill, with GrillPiece, GrillCuts, GrillFlare,
             GrillGrate and GrillChef; 6b3-C): an order is 2 long strips,
             which the scissors may cut into smaller pieces (one click a
             cut); a piece cooks through as one, with no sides and no flip
             (brief 74 item 34): done in both sides' seconds summed for
             meat and mushrooms, one side's for kimchi and garlic
             (Kit.Food.Grill.Classes DoneAt), burnt about 20 s past done,
             and a re-place only moves it; doneness shows by look and sound only, the sear marks
             darkening as it chars. Once done, a piece or a strip, cut or
             not, is picked to eat (brief 74 item 33): an uncut strip takes
             its share of the strip's bites (Kit.Food.Grill.Strip.Pieces,
             Grill.portions); one not yet done goes back only to the grill. A grill holds 16
             slots at a 6-top, 8 at a 2-top or a trench section (brief 73:
             a strip takes 4, a cut bite 1, garlic or a mushroom 2: Kit.Food.Grill
             Capacity, Strip.Pieces, Classes Slots), so 4 strips at a
             6-top, 2 elsewhere, or 16 and 8 bites. A cut bite is its
             share of the strip's length long, its slab and meat too;
             pieces with no point of their own (an NPC's) lie on a free
             place of the grate (GrillLay). Fatty cuts flare up about every 2 min (pieces there burn
             twice as fast; water puts it out, else it dies after 10 s);
             burnt pieces dirty the grate and a server swaps it (SwapGrate).
             Garlic and mushrooms are GRILL items laid as their own dish
             (Kit.Food.Table.SideRecipe); kimchi comes from the banchan.
             The server keeps each piece as one slab Part (its state as
             attributes) under Workspace.DalbitFood/Grills/<key>, and every
             client colours it (FoodTone over the eight meat Palette
             entries). The table's stew pot (Stew) holds 8 spoonfuls,
             boils one away a minute and takes back 2 from a splash of
             water. NPC diners place, cut and take now and then and
             sometimes burn one; a passing server may take a piece left
             done (Grill.helpStep), and a staff player's GRILL FOR GUESTS
             visit takes done pieces (TAKE, then DONE).
Detail       The server holds a table's setting and food as data: TableItems
             entries (Configurations, no parts) under Workspace.DalbitFood/
             Tables/<key> and Settings/<key>. Each client's TableDetail
             builds them into Workspace.DalbitDetail: in full for tables on
             its floor within 50 studs (Kit.Food.Detail; back to simple past
             60), simple farther off (a disc, a part a dish, a slab a meat
             piece, no cutlery); a near grill piece gets its meat on the
             slab. A held glass or bottle is a server copy in the hand.
Setting      An unsat grill table's empty setting (TableSetting chunks; the
             trench's and the west soban's SettingOf parts) holds its
             cutlery set and no food or drink (brief 22 item 36): at each
             place a plate, chopsticks on their rest, a spoon, a rice bowl,
             a water cup and an empty shot glass beside it toward the diner
             (Props.places); at a grill table's ends the table
             number, the napkin and utensil boxes, two empty shot glasses,
             the call button and the menu card (a 2-top: a bud vase, the
             number and the call button; the trench: its places alone).
             While the table is sat, only a seat whose diner's place is
             laid hides its empty place (brief 22 item 40, Setting,
             SettingPieces): the empty setting is split per table into
             each seat's place (a part whose centre lies within
             Kit.Food.Table.PlaceReach of the seat's plate, at most
             PlaceToward past it toward the grill) and table-wide parts.
             A seat's parts hide (never destroyed) while a place is laid
             there and come back exactly when it ends; the other seats keep
             their empty places. Table-wide parts (shot glasses, napkin and
             utensil boxes, call button, menu card, bud vase, the number
             plate) stay, but for one under the grill or a centre entry,
             hidden till the sitting ends (never the number plate). The live
             setting is laid (Setting, Kit.Food.Setting) as TableItems
             entries under Workspace.DalbitFood/Settings/<key>: at each
             diner's seat a Plate where the empty setting had one, the
             Utensils on the right toward the grill, the place glass (a
             SojuGlass) and the dipping Dish on the left; once a table, the
             centre nearest the grill: the ToolRest (the scissors, decor), 6
             Banchan (3 at a 2-top; 3 per 2 stools at the trench) and the
             lettuce Basket. A piece goes where its circle clears the grill's
             rim and every piece laid (SettingLayout), on the top (the field
             and the border band 0.04 under it), else to its other side, else
             it is left out. Every seat's empty parts are reserved before
             the centre is laid, the shown table-wide parts after it (each
             part's footprint in circles: touched, never overlapped), so
             nothing is laid on a shown empty part; a centre piece with no
             room otherwise (a 2-top's corners) goes over them, and the
             parts it covers hide till the sitting ends (never a plate). Setting.spot gives each delivered item the
             nearest free spot, a ring past the rim when none is free. The
             clients build the Utensils, Dish, ToolRest and Basket through
             SettingRecipes (SettingModels); a diner's 6c flair (FlairId)
             takes the place of the house piece.
Places       One place per diner (brief 22 items 27-29; Setting,
             PlaceRules, Kit.Food.Place): a diner's first seat at a table is
             their place for the sitting; sitting in another chair there
             lays nothing and moves nothing. A player's place holds until
             they pay the CHECK, leave the server, or are off the table for
             Place.Hold (3 min), and the
             table stays sat (its meal too) while it holds; an NPC's for
             SittingGrace. A player still seated after the CHECK takes the
             seat again as a checked place, which ends the moment they stand
             (no hold) until they order again (item 41, Setting.ordered). A
             place no one holds and no one sits at ends: its entries go and
             the seat's empty place shows again. A bench slide claims no seat on the way (the body
             carries Kit.Npc.SlidingAttribute). Seats are numbered clockwise
             from the seat nearest the number plate (the northmost at a
             table with none). A dining player's Folder Players.<name>.Dine
             carries Table, Key, Seat, Away, the Place seat and the numbered
             Seats with their mats; their client alone (PlaceClient) shows
             TABLE 12 | SEAT 3 over their place on sitting with a
             cool-white line round the place that fades with it (also with
             the switch note and on coming back; never on while simply
             seated), a disc with the number over their chair while
             away, and, in another free chair of the table, a bottom-centre
             card SWITCH TO SEAT 5? (SWITCH moves the whole place, Setting.
             move; KEEP SEAT 3, or 10 s, shows YOUR PLACE IS TABLE 12,
             SEAT 3 over the chair as their place's line shows). At
             another table it reads SWITCH TO TABLE 14, SEAT 2? (empty) or
             JOIN TABLE 14, SEAT 2? (others sit), from the server's offer
             on Dine; SWITCH there moves the personal setting and fires
             Setting.onMoved for Food, which moves the meal and own
             drinks, and the table's shared food and orders when the old
             table is left empty and the new one is unoccupied.
             A player the host desk holds a table for (a led party, an
             invitee: Setting.lead, brief 29) counts at that table before
             sitting (Setting.assigned), and its tablet's prompt shows to
             them (PlaceClient, the Player attribute LedTable).
Moving       Moving a place to another table (brief 22 item 38; Food's
             Setting.onMoved). Personal things always go: the setting
             (Setting), the glass or bottle in hand, the player's own drinks
             (entries carry Owner, the UserId whose tray laid them;
             Kit.Food.Table.PersonalClasses) and their open drink orders
             (FoodBus.move: re-keyed, or split off a ticket that also holds
             the table's food). Shared things (grill pieces, banchan,
             platters, stews, the table's open orders) stay while anyone is
             seated or a player's place is held there. When the old table is
             left with nobody and nobody else sits at the new one, they
             follow: its orders, its grill pieces up to what the new grill
             holds (the rest onto the player's plate), its table food at the
             new table's spots; then the old table resets. At a grill seat the
             meal is the player's place's, so it stays at their table while
             they sit elsewhere on an offer or after KEEP, and follows a
             SWITCH.
Ordering     Each grill has a tablet (TabletAt, else beside the grill); its
             prompt (shown to and taken from the table's diners only, brief
             22 item 32) or the panel opens MENU (MenuPanel, through HudText).
             At bars, carts and lounges one service key can cover several
             physical tops. Seats select their local top. Only existing Open
             devices also offer MENU standing, within Kit.Food.Open.Reach
             on the same floor. The visit, delivery and CHECK use that top.
             YOU and TABLE still count orders across the service group.
             An Open top clears independently after vacancy and staff
             service. Assigned horseshoes share one sitting and grace.
             An order goes to the kitchen as tickets (studio/npc/Kitchen):
             the rail, cooks, the pass, then a server's Carry, two trays a
             trip; a lower-floor tray rides the service car (ServiceLift:
             a runner loads it on 151, a lower server unloads it on 150; a
             ride timer stands in when no car reports). A player's ticket is
             always ahead of the NPCs'. The panel lists the table's open
             orders (SENT; then POURING, PREPARING or COOKING, the slowest
             item's step; CHEF'S PLATE; ON ITS WAY). Open items (ordered and
             not yet finished or cleared: what the table holds) are
             capped at 24 a player and 24 a seated diner a table
             (MaxOpenPerPlayer, MaxOpenPerDiner); the order
             row shows YOU and TABLE against them, and ORDER says why it
             is held (YOUR SHARE IS FULL, TABLE FULL). Its title row shows
             where the player sits (TABLE 12 | SEAT 3, or a place's name
             and seat); JOIN beside CHECK opens builder1's JOIN MY TABLE
             at a grill table. Leaving the seat or walking out of range
             during a standing visit closes the panel. The
             unsent basket waits for that table until the meal ends. Its
             boxes come from MenuLayout (tests/menulayout.luau): the item
             list and the orders' window show whole rows only; on a short
             screen the category chips scroll in one row so the list keeps
             MinListRows; an order's line is its first item and +N MORE.
             Each tablet Model also carries the attribute OrderRow (brief 71;
             OrderRowRules.ATTR.Row), the table's open items for the row of
             icons each client draws over it: a JSON string
             (OrderRowRules.encode) of one entry per ticket per menu item,
             oldest ticket first: { id "<ticket>:<item>", item, count, phase
             Waiting | Cooking | Carrying | Landed, start (server time,
             workspace:GetServerTimeNow), length (seconds), done }.
             ServerScriptService.DalbitFood.FoodOrderRow writes it (FoodTablets
             steps it each food pass; the logic is the pure OrderRowFeed) for
             every grill tablet and every tablet place's tablet, NPC parties'
             tickets included, only when it changes; unset until the tablet
             first has an entry, "[]" once it has had one and has none. Phases
             follow the panel's word (FoodRules.stateWord): Sent is Waiting;
             before the plate is made Cooking (cook plus plate seconds from the
             ticket); plated and not yet picked up Cooking with done; from the
             server's pickup (FoodTray.pickup, wired by Food.server's
             tablets.usePickups) Carrying, its length the straight line to the
             tablet times Kit.Food.OrderRow.Detour at Kit.Npc.WalkSpeed plus,
             for a lower-floor tray, the legs to the service lift's stands and
             Kitchen.ride; Landed from FoodBus.Delivered for LandedFlash plus
             FadeSeconds. An NPC ticket has no basket: each kitchen class
             shows Kit.Food.OrderRow.ClassItem's menu item.
House        Service (one job queue) carries Order, Bill, Visit, Cook,
             Plate, Lift and Carry; a party orders as it sits and is Served
             when its last tray lands. At server start a party already
             mid-stay has its meal on the table at once. Staff acting in
             place carry NpcBusy, a server walking a tray to a table or the
             lift NpcCarry (for the walking manners). NPCs play the food
             one-shots (tongs, scissors, ssam, the first-bite nod, tray
             set-down, check, lift load and unload). A ride-along floor
             (an entry { Seconds, RideAlong } in Kit.Food.Kitchen.LiftRide;
             Kit sets none, so no tray rides along) has a main-floor
             server (RideZone, DiningSouth) load the tray, ride the service
             car up with it (a Lifts.depart rider ticket on the service
             bank; set onto the landing when no car takes it), carry it to
             the table, and ride back to its post. FoodBus.setRoute(where,
             fn) gives a floor's or a staff site's walks scripted waypoints:
             Bars sets SKY GATE's park's (Kit.Npc.ParkSite), the tea
             attendant's way from the kiosk over the stepping stones to the
             jeongja (JeongjaRoute).
             A player's CHECK (FoodBus.bill) goes to a server covering the
             table's area; on a ride-along floor with nobody there a
             RideZone server rides up with no tray, presents it and rides
             back, never turned on the way. A seat in no seat group orders
             and asks for the check as a one-seat table whose area is its
             place.
Hand         Seated, the cursor decides what is hovered and clicked
             (HandClient; HandOn and HandKey on the character, set by the
             server): the item it is directly on (its ray's hit, the side
             of a tall bottle included, else the topmost footprint at its
             point on the table; over empty table nothing), and holding
             something the spot under it. The mouse icon stays shown. An
             IK arm (never an animation) only animates toward the cursor,
             waiting at the table's edge when the cursor is off it, and
             carries chopsticks for every food (raw meat, cooked food,
             banchan, rice and stew; no tongs, no spoon) or the glass
             itself. Seated, the hotbar holds two Tools (brief 74 item
             35): CHOPSTICKS, and SCISSORS at a table with a grill (ToolSeats,
             SeatToolRules; given on sitting, taken on standing). With the
             CHOPSTICKS or nothing out, a click on food loads it into the
             chopsticks; with the SCISSORS out, a click on a strip on the
             grill cuts it there, and a click on other food loads it and
             brings the CHOPSTICKS back. Click to pick, click to place (nothing held
             down); right-click puts it back; one thing in hand. With an
             empty hand only the item under the cursor gets a thin brass
             outline; holding something, every valid spot glows faintly and
             the one under the cursor brightly (C1's spots under
             Workspace.DalbitFood/Spots/<key>, Spots and SettingSpots). A
             click on no valid spot ticks softly (HandTick), a click on
             nothing empty-handed does nothing, a missed grab clicks
             (HandMissed). The remotes Hand, HandResult, HandAim
             and Tablet (Hand.REMOTE) are made and checked by HandServer;
             the hand replicates to every client (HandInterp). On foot
             the hand is on (no HandKey) while an item you may pick lies
             within Kit.Food.Eat.Reach, or while you hold something: the
             item under the cursor's ray outlines; holding, the free spots
             of your group's or Open tables in reach glow and a click
             places there; right-click puts it on the nearest such spot,
             else back where it came from. The arm keeps its walk swing,
             reaching only on a click, and carries a held item at the
             chest (HandStand, HandPresence). LEFT-HANDED
             (Kit.Settings) reaches with the left arm. Contract:
             docs/detail-notes/6b/interfaces.md C1 to C8.
Eating       Take a food or drink tool out and press (a click, a tap or
             the gamepad's right trigger) anywhere that is not one of
             your table's spots: a bite, sip or swig (ToolIntent rule 7;
             the head is no target, brief 37). Every food takes several bites and empties in steps
             (Kit.Food.Eat.Bites: 2, a wrap 3, rice 5, a grill strip's piece
             a piece's bites for each of its pieces; a shared dish gives 6
             portions). A lettuce leaf on your plate with meat on it
             folds into a wrap. Food goes back to the table when you stand;
             a drink stays in your hand (Eat on the server owns HeldItem,
             HeldKind, SipAt and the welded Held model). The toast (T, or
             LeftAlt and a click) raises what each diner holds on one cue
             with one clink at the centre (Toast); ToastDone fires for 6c.
Wrap book    The first bite of a new classic earns NEW WRAP and counts
             toward SSAM MASTER. The book waits for a successful profile
             read or save, except in session-only play. Once it returns,
             take a fresh first bite to discover a classic missed while
             the book was unavailable.
Drinks       Hold the click over a glass to pour (EatDrinks, PourRules,
             Kit.Food.Pour): a shot glass fills in about 1 s, a beer glass
             in about 2; holding 0.5 s past full spills a puddle (the Spill
             recipe) that a server wipes (WipeSpill), and the 3rd spill in a
             meal costs 5 MOON. A swig drinks from the soju bottle; a shot
             of soju poured into a beer makes a somaek. A beer order brings
             a brown bottle and beer glasses (Kit.Food.Table.DrinkLay),
             makgeolli a brass kettle and bowls, barley tea a teapot and
             cups (both pour as the soju bottle does), and each cocktail
             comes poured, one glass each, in its vessel: highball (Full
             Moon, Blue Hour), coupe (Eclipse, Gramophone), stem glass
             (Halo), tall glass (Moonwater, Lightstick Soda with its glow
             stick), rocks glass (Umbra Old Fashioned, Oxblood Negroni,
             Walnut Smoke); FoodDrinks builds them from Kit.Food.Models
             and Kit.Food.Table.Vessel names them. Any other drink brings
             the soju bottle and shot glasses. A steel water
             bottle on the table fills cups, puts out a flare-up, thins the
             stew and works as a chaser; burnt pieces and stems go in the
             scrap dish. Drinks feed Tipsy (ServerStorage.DalbitFood Drink
             and Chaser events; studio/player TipsyTracker).
Tray         A server carries the order's real items on a walnut tray
             (FoodBus.trayFor, then setDown at the table; two trays a trip,
             Kit.Food.Tray). At a tablet place the server commits the
             reserved spots before Delivered. A seat without a top uses
             SeatServe's search and handoff, never the routing marker.
             Elsewhere Delivered lays the items at their spots.
Cards        Every ordering screen (the MENU panel at grill tables, bars,
             the cart and lounges) and the MOON panel's SHOP list items as
             cards: the item's real model (FoodModels through FoodRecipes)
             in a ViewportFrame at a three-quarter view, turning while the
             cursor or a finger is over it, over its name and its price or
             - count + (MenuCard, MenuCardLayout, MenuCardModel;
             Kit.Food.Menu.Card). Tapping a picture adds one; ORDER sends
             everything picked. A shop card shows OWNED or WORN.
Sounds       The table's sounds are library picks (Kit.Sound.Assets; the
             list in docs/detail-notes/6b/6b3-sounds.md); none is uploaded.
             The hand's two (Kit.Food.Hand.Sounds: HandTick, HandMissed)
             play from HandClient and the hiccup from TipsyTracker; the rest
             are named by use in Kit.Food.Sounds for their players to read.
Events       ServerStorage.DalbitFood: MealComplete (a sitting ends after a
             served ticket and a bite), GiftDelivered, ToastDone, EatCall
             (the command bar's bridge to Eat in Play).

32. THE UPDRAFT (brief 30; docs/prompts/30-updraft-edges.md)
------------------------------------------------------------
A wind up-draft carries a player who jumps or falls off a fall edge back onto
the floor inside its guard (the user, 2026-10-31: "an invisible force like
wind strongly acts on the player and carries and pushes them back on to the
safe standing area"). It is the one jump-prevention measure: no invisible
walls; the balustrades and guards stand as built.
Edges         UpdraftRules.edges, from Kit.Detail, SKY GATE's park page
              (ServerStorage.DalbitContext.SkyGateParkPlan) and Kit.Updraft
              (no coordinates typed), each a straight run of a guard in its
              owner's frame (UpdraftEdge: a point on the guard's centre line,
              the unit directions along it and outward). GUST's ring (brief 66
              21.37, the user: "Keep it so a player cannot jump off gust
              tower"; UpdraftRing, owner OwnerBuilding, in plate terms): the
              rail on block 2's band round the ring outside J, one edge per
              straight run of it (Kit.Updraft.Ring: an entry per face and
              chamfer, East1, East2 and on, each with its Spared boxes, an
              opening's; the rows copied from GUST's built band, held to it by
              tools/rs/seoul-facades/tests/gust_ring_kit.rs), its floor the
              eave's top at the rail's foot, rising along the run (slope), its
              guard the rail's top, open up to J's roof (Plan.Z_DECK_TOP).
              Each run catches only in its own sector from the ring's hub
              (GUST's axis, Kit.Building's plate point), so nothing inside the
              rail is caught: inside GUST's junction storey (J, its court, the
              hall and its tower, the park round MOONLIGHT, the portal's ends
              and decks, the building) no updraft catch fires (brief 66 21.37,
              the user: "just disable the safety lift inside gust skyfloor
              entirely"). ParkEdge1, ParkEdge2 and on (owner OwnerPark, on the
              page's FRAME; UpdraftRules.parkEdges): one per entry of the
              page's EDGES, along its axis, its guard line, outward side and
              open span the page's, on the park's datum (plan z 0), its guard
              GUARD.top high on a GUARD.shoe-deep shoe, open up to the visit
              box's top (BOX.z1), sparing nothing, and where the DECK reaches
              the guard its span a step DECK.rise up. With no park page the
              server warns and the park has no edges. Stand boxes (brief 68
              (c), UpdraftStand): every BasePart tagged Kit.Updraft.StandTag
              is a box of extra standing ground past a guard (a sky car bay's
              deck, its walkable top inside its own glass guard), upright,
              read once at server start and taken into each owner's terms
              through its frame. It joins the Spared list of every edge whose
              band or net its footprint meets (out to NetOut and NetOut past
              its ends; a ring entry's runs share one list),
              as its footprint along its own axes (the spared box's ux and
              uy), from its bottom up to that edge's ceiling; and its four
              faces are fall edges of its owner (the first of
              UpdraftRules.StandOwners, Building then park, whose edges it
              meets), each on its face, its floor the box's top, its guard
              StandGuard high (the house balustrade's), open up to StandHead
              over it, its hub the box's centre. A face catches only where its
              owner's other edges already have the root outside their guards,
              so the side that meets a lobby or a park's gate never catches.
              A box that meets no edge, or more than one owner's, is warned.
              With none, the edges are as without the feature. Not fall
              edges: the portal's ends (inside the ring), the lower floor
              under the portal (glazed: Facade.lowerLines' LowerSouthPortal and
              LowerNorthPortal), the stair void (it lands on the lower floor),
              the lift shafts (section 22, Void net), the district's deck and
              sunken market (guarded; a fall lands on the street).
Zones         In an edge's terms (along it, out past its guard's centre line,
              up from its floor). The band: from BodyHalf past the guard's
              outer face (a player on the rail top is left alone) out to
              BandOut, along the run and BandSide past its ends, from NetDepth
              under the floor up to the edge's ceiling. The net: from NetDepth
              under the floor down to where a body's feet are at the highest
              head the street reaches (DistrictPlan GROUND_Z + REACH: no one on
              the street or its deck, even on a prop a body tall, is netted),
              out and along to NetOut, Direct beyond GustReach of the set-down
              point. A run with a hub (the ring's) catches only in its sector,
              and any edge never inside its spared boxes. Pure tests on the
              root's position, no parts. A band beats a net; among several
              zones, the nearest set-down point wins. An edge is live while its
              owner is built: Kit.Updraft.OwnerBuilding (the Building) or
              Kit.Updraft.OwnerPark (SKY GATE's park garden element under the
              Seoul root's towers, which the Seoul build makes), each a path
              under Workspace the server checks every Scan. A root's place is
              taken into each owner's frame (the Building's Kit.Building, the
              park's the page's FRAME) and every edge is tested in its owner's
              plan terms, as are the net's bottom and the carry's and the
              set-down's points and facing, brought back to the world through
              the same frame (BuildingFrame).
Riders        A player whose Humanoid.SeatPart carries one of
              Kit.Updraft.ExemptSeatTags (a sky car's seat,
              Kit.SkyCar.Names.SeatTag; UpdraftRules.exempt) is never caught,
              carried, netted or set down at any edge: the cars fly out past
              GUST's ring and the park's guards. The client lets go of any
              carry its rider is in; the server's scan skips the rider and
              clears its record.
Carry         The client script ReplicatedStorage.DalbitPlayer.Updraft carries
              its own player (the client owns its character): a root entering
              a band starts the carry (UpdraftRules.carry), a LinearVelocity
              on the root toward the curve's point (its velocity plus Gain
              times the distance off it), capped at Strength body weights: a
              force, so holding forward can't beat it and the body visibly
              leaves the edge. Out: the outward run braked to rest over
              OutTime (a walking jump about 5.3 past the line, a sprinting one
              to OutMax, or out to clear the floor's outer edge where it
              stands further: the ring's eave), lifting Lift over the entry and
              clear of the guard's top by Clear. Hang: HangTime. Back: over
              BackTime to ReturnInset inside the line, SetSide in from the
              run's ends (UpdraftRules.returnPoint); moving along onto it at
              its height until it is past the guard's inner face, then down to
              SetDrop over standing height on the floor there (the ring's
              eave where it rises), where it lets go. About 2 s in all. A body
              still past the guard at the end starts another; a body
              CarryBreak off the curve (moved or stopped by something else) is
              let go with no more than the curve's own speed
              (UpdraftRules.release), never thrown.
Net           A root in the net within GustReach of its set-down point gets
              the stronger gust (NetStrength; its rise at NetSpeed, from
              OutTime to NetRiseMax, standing off the slab's edge within
              NetOutShare of it; NetHang; the same back); further out it is
              set down at once, standing, facing in. The server script
              ServerScriptService.DalbitPlayer.Updraft, every Scan, sets down
              any player still in the net NetGrace after reaching it
              (NetLatency for one too far for a gust) and NetLatency past the
              end of its gust's carry, the same way; a scan that errors is
              warned once per message and the next one runs.
Gusts         The server alone announces each gust, once per carry
              (UpdraftRules.announce): the character attributes UpdraftKind
              (Band, Net or Direct; cleared once its gust's carry ends) and
              UpdraftGust (the server's time), for a
              root its scan sees enter a zone, for each set-down it makes, and
              for a client's own Direct set-down, which the client reports
              through the RemoteEvent Kit.Updraft.GustRequest under
              UpdraftConfig. The request is trusted for nothing: it passes
              DalbitShared.Limiter (one per GustRequestGap, a Direct gust's
              length, per player) and only marks the player; a scan plays its
              Direct gust only when a scan saw the root out past a live guard
              (UpdraftRules.pastGuard) no earlier than SetDownWindow before
              the request and a scan sees it on a set-down row
              (UpdraftRules.atRow, within RowSlack), both within NetLatency of
              the request (UpdraftRules.settle). Every announcement spends
              that record, so one set-down plays one gust; a refused request
              is warned once per reason. Every client then plays the gust at
              that character: its sound, Kit.Sound.Assets.Gusts (the city
              gusts, preloaded) as a one-shot, an AudioPlayer in the root
              wired to an emitter there (InverseTapered, SoundNear to
              SoundFar), swelling over the rise with its pitch from
              SoundPitchFrom to SoundPitchTo and fading over the set-down, a
              character's sound so the Mixer's Effects (section 29); and its
              streaks, StreakRate thin parts a second in the UI's cool white
              (Kit.Display.Led, SmoothPlastic, in the local Workspace folder
              UpdraftStreaks), rising StreakSpeed round the body for
              StreakLife, faint (StreakTransparency at most), none with the
              viewer's REDUCE MOTION on (the sound stays).
Values        Kit.Updraft; the client reads it from its copy of Kit
              (ReplicatedStorage.DalbitShared.Kit). The server publishes
              ReplicatedStorage.DalbitPlayer.UpdraftConfig
              (Kit.Updraft.Config): NetBottom, one Configuration per edge with
              its fields (stand on a stand box's face), Live and a
              Configuration per spared box (ux and uy where it has an axis),
              and the Folder Frames (UpdraftNames.Instance.Frames) with a
              Configuration per owner, named by its UpdraftRules.Owner key,
              holding its frame (DalbitShared.FrameAttributes). Offline tests:
              studio/player/tests/updraft.sh (the edges, the zones, nothing
              caught inside GUST's storey, the set-down points in no zone, the
              carry's peaks, clearances and continuity at the ring's faces and
              chamfers and the park, the sound's envelope, the streaks, a
              client's Direct request and its limiter),
              studio/player/tests/updraft_ring.luau (the ring's runs and their
              sectors) and
              studio/player/tests/updraft_skycar.luau (a rider exempt; a stand
              box spared by the ring, on a turned building frame too, and by
              the park; its faces catching past it, never inside the rail or
              the park).
Build         The guards are the built ones: GUST's band rail (the Towers'
              Seoul build) and the park's guards. The zones are script-made,
              with no parts.


33. THE SEOUL 2100 DEVELOPMENT: 한마당 CONVERGENCE (brief 42)
------------------------------------------------------------
Status: live in MOONLIGHT; brief 60's kit towers (NEEDLE, GUST, SKY GATE) with towerfix2 from
main f88c36a12, section stamps 4ba9a42047eb (2026-11-11): every part under DalbitSeoul locked.
A stadium and three towers east of the city, built from the Seoul_2100
archive (1,806 objects) one for one, at full scale (0.3 m a stud), from parts
and built-in materials. Finishes are Kit.Palette and Context.Finish only,
plus Kit.SeoulTowers.Finish.TowerWhite, the towers' lit edges (answer 54).
Where          The root is the DJ platform's centre at plan (1700, -200) on
               the street (GROUND_Z), on Dalbit-daero's centre line, about
               1,610 studs east of Moonlight: the only placement value
               (ROOT_XY in seoul_plan.py). Archive metres (x east, y north)
               map to plan studs (1700 + y / 0.3, -200 - x / 0.3), a pure
               rotation: plan yaw = archive angle - 90, plan z = archive z /
               0.3 above the street. The archive's south faces plan west.
Axis           Arrival runs straight east along the boulevard to the grand
               entrance (the 4th) at (1455, -200): a double-height glazed
               portal in the oak-piered drum under its oak arch. 바람 GUST
               (B, the twisting tower) on the north at (1512, 142) and 하늘문
               SKY GATE (C, the open crown) on the south at (1500, -563)
               frame it (answers 109 and 112); 바늘 NEEDLE (A, the faceted
               spire) at (2105, -200) stands behind the stadium on the axis.
               Each tower's spot is its footprint's area centroid
               (SeoulPlan.Root.landmarks). The archive's objects span plan x
               1335 to 2273 and y -742 to 342 (Root.bounds).
Root           Workspace.DalbitSeoul (SeoulNames.Root), a Model carrying
               BuildVersion (SeoulPlan.Root.version, the last whole-root
               build) and one version per section (SeoulNames.Attr.
               SectionVersion, for example BuildVersion_Stadium: the plan the
               section last matched), with six section
               models in this order, each built by its module in
               ServerStorage.DalbitContext (SeoulNames.Models, .Modules):
                 Site        SeoulSite        plaza, grounds, exits' paving,
                                              service heads, the loading yard
                 Stadium     SeoulStadium     drum, concourse, floor, entrances
                 Production  SeoulProduction  DJ platform, compounds, pylons, rig
                 Towers      SeoulTowers      NEEDLE, GUST, SKY GATE, lobbies,
                                              sky floors
                 Below       SeoulBelow       the technical levels, tunnels
                 Roof        SeoulRoof        the stadium roof
Streaming      The towers are Persistent, as the city's. Everything else is
               Atomic chunks streamed near the player, each a model of at
               most Root.chunk (1,000) parts, named <prefix>_<n>.
Attributes     Every built object carries SourceObjectId (its archive id),
               SemanticGroup (the archive's parent_group), ComponentType and
               PlacementGroup (SeoulParts.stamp). An object the archive lacks
               has the id "house.<archive group>.<role>.<nnn>". A lit strip
               in the show's data carries ShowDomain and ShowSample (its
               1-based index in that domain). The names are SeoulNames.Attr.
Plan           studio/context/seoul_plan.py is the source of truth. It reads
               the archive (data only) and runs the sections seoul_site,
               seoul_stadium, seoul_production, seoul_towers, seoul_below,
               seoul_roof in that order (a later one reads the earlier tables
               through ctx; an absent script leaves its table empty),
               prints its checks (1 the archive's counts, 2 the transform and
               landmarks, 3 the clearances: 275.6 to the Bamboo Prism and
               360.6 to the Jade Pagoda (each at least 30), 152.2 to the
               plate's east edge and 252.6 to the district's (each more than
               0), 297.3 to the east taxi route's waypoints (at least 60), 4
               its spline; each section's own checks; the fall limit
               against FALL_Z, GATED until a section reports Lowest) and
               writes SeoulPlan.luau (Root and one table per section, split
               per section) and DalbitShared/SeoulShowPlan.luau (Root's x, y,
               z, mPerStud, version and each section's client table, for
               clients and Kit.ShowVenues, with its export type SeoulShowPlan).
               --check prints and writes nothing. Both are generated, never
               hand-edited; studio/context/tests/seoul_plan_check.py checks
               they are current.
Rows           A section emits geometry through the shared row writer
               (seoul_rows.py, RowWriter via ctx.rows(); schema in
               docs/detail-notes/seoul/rows.md): Models (ten cells: name,
               parent, stream atomic, persistent, default or nonatomic,
               which only seoul-core writes, pivotAttr and the six pivot
               cells), Parts (box, wedge,
               cyl, ball; finish "P:" Kit.Palette, "F:" Context.Finish or
               "K:" Kit table, each with an optional tone step), Meta, names,
               tags, attributes, Lights, Attachments, Beams, Gates, Emitters,
               Signs, Interiors, TabletPlaces and TabletSeats. Every row is
               a flat list of numbers (strings are indexes into Strings, so
               the plan types as { { number } }). SeoulRows.build(sectionModel,
               tables, plan, kit) builds them after SeoulRowsRead.read has
               checked every row, so a bad set errors whole before anything
               is built; it yields after every Root.chunk writes. SeoulShow
               marks the show's rig and fixture runs with VenueNames' tag and
               attributes (the plan carries only run ids and the venue id).
Build          Build5o's seoul kind: Build5o.seoul(folder) runs SeoulBuild.
               build (SeoulParts the shared helpers: Kit's helpers at heights
               above the street, stamp, model, chunker) in Edit through
               execute_luau, nothing at server start; Build5o.spawn("seoul",
               folder) and Build5o.status("seoul") run it in its own thread.
               Build5o.swap("seoul", built) is SeoulBuild.swap: the live
               Workspace.DalbitSeoul goes to ServerStorage.DalbitSeoul_PreSeoul
               (an existing backup refuses it) and the sibling build takes its
               place, no write moving more than Root.chunk +
               Kit.SeoulSwap.overCap parts; a Workspace holding two roots
               refuses. The default for a Seoul change is smaller: SeoulGraft
               compares a section built unparented with the live one
               (SeoulFingerprint) and swaps only the chunks that differ, keeping
               the old chunks in ServerStorage as SeoulGraft_<label> until after
               the user saves, and SeoulPatch copies tags and Locked with no
               swap (docs/ops/build.md "Seoul: swap only the chunks that
               differ").
District       district_plan.py takes the Site's district-facing values
               (seoul_site.district, through seoul_plan.district_interface):
                 Boulevard   Dalbit-daero runs on east of Saebyeok-gil (a
                             3-way there) to a dead end at x 1405, the entry
                             plaza 45 studs short of the drum's face.
                 Hanmadang-gil 한마당길, the stadium's service road, one
                             lane each way with Saebyeok-gil's sidewalks,
                             from a signalled T (BVxHG) at x 1149, east of
                             the Bamboo Prism and west of SKY GATE's
                             footprint: south till its walk clears the south
                             tower by the setback (further where the yard
                             needs room; 33.1's South leg), east to the
                             truck ramp's axis, north on it to a dead end at
                             the ramp's head, the loading yard beside it on
                             the east; two unsignalled bends. The east leg's
                             line, the last leg and the yard follow s5's
                             TruckRamp (33.1's Ramp and Yard).
                             Each site walk's furniture band and joints run
                             to its ends, cut back only at a built fillet.
                 Edge row    the east edge row is cut only on the boulevard's
                             line (2 lots dropped, 1 trimmed).
                 Plates      the ground plate's 9 tiles (and its run east,
                             g_plate_east, where the east tower stands
                             within its setback and east_lawn of the
                             plate's east edge: east to its footprint's
                             east edge plus both, across its y range grown
                             by both) are cut under the
                             stadium (1450, -450, 1950, 50), under each
                             tower's footprint's bounding rect, at the pit
                             and the moon pool, and at each section's
                             PlateOpenings (the tunnels, the ramp); check 6
                             of district_plan.py counts the plates left.
               The Site's walks are sidewalk-only blocks along both streets.
               Check I of district_plan.py keeps every lot, sidewalk, edge
               row and site walk off all roadways, every roadway and site walk
               the setback off each tower's slot and each Seoul footprint, and
               every roadway and site walk off the plate's cuts and openings.
Files          Generators: seoul_plan.py, seoul_rows.py, seoul_site.py (and
               the section scripts); constructors and names: SeoulBuild,
               SeoulParts, SeoulNames, SeoulRows, SeoulRowsRead, SeoulShow;
               suites in studio/context/tests/ (seoul_core, seoul_plan_check,
               seoul_rows_test, seoul_show).

33.1 SITE (s1)
--------------
The development at street level outside the drum: the ring plaza, the entry
plaza, the twelve exits' paving, the grounds with their lawn, groves, paths
and walks, the loading yard and the service entrance heads; and the
district-facing values district_plan.py lays Dalbit-daero's extension and
Hanmadang-gil from. The design's contract is seoul_landscape.py's docstring.
Files          studio/context/seoul_site.py (the district-facing block, the
               landscape adapter landscape_district, the Site's checks) and
               seoul_landscape.py (the design, its API and a stand-in run)
               with seoul_landscape_base (the values D, Site, the Out
               writer, paths and pads), _entry (the entry plaza), _geom
               (plan geometry) and _checks (.py). Generated: SeoulPlanSite.
               Names: SeoulNames.Site. Constructor: SeoulSite.luau. The
               district's side: district_plan.py (SITE_PROFILE,
               service_streets, site_walks, corridor_cut, site_plate_cuts,
               check I), which reads the block through
               seoul_plan.district_interface.
Tree           Workspace.DalbitSeoul.Site: Atomic chunk models of at most
               Root.chunk parts, named by family and number (PlazaSlabs1,
               Entry1, Lawn1; the families PlazaSlabs, PlazaBands, PlazaBed,
               PlazaFoot, PlazaKerb, Entry, Exits, Walks, Kerbs, Paths,
               Yard, Service, Lawn), and the street pieces' chunks
               (SeoulNames.Site.PiecesModel).
Derivation     Every value comes from the root (ctx.root), the archive (the
               drum's outer radius, the exits, the portal columns and
               footings), the towers' footprints and context_plan.py's tower
               slots. ctx.footprints() gives seoul_towers' footprints when
               its section defines them, else the archive's outlines
               (ctx.footprint_source()); a footprint may be concave and is
               split into convex pieces for cuts. Each tower is found by its
               position (seoul_plan.side_tower, answer 109), never named for
               its side: the east tower has the furthest-east footprint
               centre; of the other two, the south tower's centre lies south
               of the root's y and the north tower's north of it.
Profile        district_plan.py's SITE_PROFILE: setback 30 (SETBACK, a
               tower's least distance from any curb), half width 11 and
               sidewalks 8 (Saebyeok-gil's, ST["EE"]): a 22-stud road, one
               lane each way.
Boulevard      Dalbit-daero's centre line is the root's y. Its paving ends
               ENTRY_PLAZA_DEPTH (45) short of the drum's west face (the
               root's x less the drum's outer radius), where the entry plaza
               starts, in a dead end with a sidewalk across it; a check holds
               that end about 440 east of Saebyeok-gil's centre line (answer
               39 item 5). Saebyeok-gil meets it at a 3-way (BVxEE).
Hanmadang-gil  한마당길 (answers 62 and 65), the stadium's service road,
               centre line points from the boulevard (legs HG, HE, HY):
                 T          a signalled T (BVxHG). The south leg's x is
                            midway between the Bamboo Prism's slot
                            (ESE-mid) plus the setback and the half width
                            and the south tower's footprint's west edge less
                            the same, rounded to a whole stud
                 South leg  to the south tower's footprint's south edge less
                            the setback, the half width and the sidewalk,
                            rounded down, so the north sidewalk's back
                            stands the setback off it; further south where
                            the yard needs it (the ramp's head less the
                            yard's depth, the half width and the sidewalk,
                            rounded down)
                 East leg   east to the truck ramp's axis
                 Last leg   north on the ramp's axis to its head, a dead end
                            with no kerb across it: the roadway runs on into
                            s5's ramp, so a truck drives straight down
               The two bends are unsignalled (both streets the service
               road's). The site's walks are sidewalk-only blocks
               (SITE_BLOCKS: no lots, no buildings) along both streets, the
               curb turning on a fillet pad at each corner.
Ramp           The plate opening named TruckRamp among the sections'
               (ctx.plate_openings()): its axis the opening's middle x, its
               head the opening's south edge. seoul_below.py isn't on this
               branch, so the last leg runs on S5_RAMP_FALLBACK (s5's
               figures). A check holds the ramp the setback off the east
               tower's footprint; short of it, a WARN on the fallback, a
               FAIL on s5's own TruckRamp (answer 78: s5 moves it).
Yard           The loading yard (answer 47), YARD_SIZE 100 by 90 on the
               road's east side: its west edge at the east sidewalk's back,
               its north edge on the ramp's head. The east sidewalk stops at
               its south edge, so its whole frontage is a driveway. Where it
               comes within the setback of the east tower's footprint it
               moves south a stud at a time (its south edge staying north of
               the east leg's sidewalk), then east up to its own width; where
               nothing fits it stays, a WARN line prints and a check fails.
               Concrete pour panels on a Charcoal bed, Ceramic edge lines,
               three truck bays along its north edge with bollards either
               side, lamps at its corners and the guard booth (경비실
               SECURITY) in its south-west corner by the road.
Plaza          The ring plaza to r 340 (D.plaza_r): Stone slabs in polar
               courses on the house's 8 grid, a Paving band every second
               line, a BlackStone kerb at its edge, a dark foot course with a
               brass line round the drum, collars round the portal columns.
               Each exit's route is paved in a dark band with brass edges to
               the plaza's edge, or up to a tower's face where it lands on
               one (the lobby's entrance). Trees in grates ring it at r 325,
               lamps, benches and bins between them. Over the plaza a
               BlackStone kerb along each tower's faces covers every course
               cut against its footprint.
Entry          The entry plaza on the axis from the boulevard's end to the
               drum, as wide as the boulevard and its sidewalks: tiles on the
               8 grid with Paving bands, borders, the brass axis line, the
               한마당 CONVERGENCE inlay in brass, bollards across the
               boulevard's end and the wayfinding totem.
Grounds        From the district's east edge to the plate's (that plus
               G.reach), and from the south leg's outer walk edge to its
               mirror about the axis (further north as the promenade moves),
               and over the ground's run east under the east tower
               (district_plan's g_plate_east) where it has one:
               a 12-stud walk round each tower's free faces outside the
               plaza (cut where a gallery enters), primary paths 12 wide and
               others 8, junctions under dark pads. The paths join the plaza
               to the boulevard's walks, the service road's walk, each
               tower's walk and the yard; a primary path north or south from
               the plaza steps aside of a tower in its way (axis_x). The
               north promenade lies on the service road's walk mirrored
               about the axis, or further north to keep the setback off the
               north tower (Site.north_walk), and runs from over the north
               tower to over the east one. Lawn strips 8 deep fill the rest,
               a step under the paving, with seeded groves, and lamps every
               40 along the paths and walks.
Service heads  A BlackStone pavilion over each of s5's stairs the site heads
               (the north-east service stair and the yard's): walls where no
               other owner closes it, a bronze door any player opens (sound
               Flush), the lit sign 서비스 출입구 SERVICE ENTRANCE and a
               ceiling light. A head whose opening lies inside a tower's
               footprint isn't built (a WARN line). Kerbs frame the ramp's
               trench (with a guard rail), s5's openings and the heads; a
               paved landing stands before each door s5's heads open onto
               the site.
Levels         Every paved top at z 0, as the district's sidewalks, on a bed
               down to the plate's top; overlays stand whole
               Kit.Detail.COPLANAR_SET steps over it. Inside the plate's cuts
               the site closes the street from below, never under the
               plate's underside.
Plate cuts     PlateCuts: the drum's bounding square about the root and,
               when the footprints are seoul_towers', each tower's
               footprint's bounding rect (the towers build their own floors
               at grade). The site paves and closes all of them but the
               drum's disc and the footprints. district_plan.py cuts the
               ground plate at these and every section's PlateOpenings
               (site_plate_cuts).
District       The east edge row's lots on the boulevard's line
               (BV_CORRIDOR) are cut back to its north sidewalk's back or
               dropped (corridor_cut, answer 17). Check I of
               district_plan.py keeps every lot, sidewalk, edge row and site
               walk off all roadways, every roadway and site walk the
               setback off each tower's slot and each Seoul footprint, and
               every roadway and site walk off the plate's cuts and openings.
Checks         seoul_site.checks: the road (each leg's sidewalks' backs at
               least the setback off the development, the west curb the
               setback off the Bamboo Prism's slot, the T's room between the
               slot and the south tower, each less the setback, the half
               width and the sidewalk, not negative); the ramp (the
               carriageway inside it, its setback, the last leg on its axis
               to its head once s5's ramp is present); the yard (outside the
               drum, nothing inside it, off the rig's footings, the setback
               off the east tower, on the plate, beside the ramp); the
               district (the paving meets the entry plaza, the centre line,
               the extension, the cuts leave every roadway and walk on the
               plate). Then seoul_landscape_checks: no part over another
               owner's outline, the bounds, the north promenade's setback,
               every exit and entry paved, path widths, no holes, the cuts
               closed from below, a walk flood over paving from the entry
               plaza to every exit, tower walk, the yard and every door, the
               kerbs, the chunks and the part count against the site's aim
               (12,000 to 25,000; the budget's top 35,000).
Build          SeoulSite.build(sectionModel, plan, kit), SeoulBuild's Site
               constructor: SeoulRows.build over plan.Site's part rows, then
               each Pieces row (SeoulNames.Site.PieceColumns: kind, x, y, z,
               yaw, seed) through its StreetKit constructor (tree, grate,
               lamp, bench, bollard, bin, planter) at Root.z + z into a
               scratch model, moved whole into the Pieces chunks
               (SeoulParts.chunker). Every Pieces row is checked first: a
               bad one errors naming SeoulSite before any piece is built.
Tests          studio/context/tests/seoul_site_test.py (the ramp's setback
               WARN and FAIL, concave footprints, the footprint protocol,
               the walks' reflex corners).
               python3 studio/context/seoul_landscape.py runs the design and
               its checks on stand-in district values.
Values         Finishes Kit.Palette keys only (Stone, Paving, Concrete,
               BlackStone, Brass, Lawn, Charcoal, Ceramic, Glass, Fin, Glow,
               Hood); levels, joints and the grid from DistrictPlan (G,
               DETAIL_PLACES); the street pieces StreetKit's; the design's
               dimensions seoul_landscape_base's D, the district-facing
               ones seoul_site.py's (ENTRY_PLAZA_DEPTH, YARD_SIZE).

33.2 STADIUM
------------
Workspace.DalbitSeoul.Stadium, round the DJ platform at the root. Archive
metres (plan studs = m / 0.3) and degrees (CCW from archive east) here.
Built          In the generated plan, without the forks (the total to be
               confirmed): the outer wall 3,992 (its budget line, its show
               strips among them), floor 2,215, drum and concourse 2,743,
               entrances (to be confirmed; the inner wall 1,927 with its
               pier lines among them), the lobby ceiling 93, DJ platform
               1,231; 31 signs. The forks add 4,089 parts (to be
               confirmed). Models and lights in all, with the forks: to be
               confirmed. The warm lines are Glow strips; every show line
               (the forks', the outer wall's and the inner piers') is Tower
               white; real lights in the concourse's coves, the lobby, the
               DJ sets, on the ring beam's oak (40 Kit.Light.Soffit) and on
               the forks (45 Kit.Light.GardenUplight).
Floor          Floor01..06 (60-degree sectors): the slab, top 0 and underside
               -0.5, from the stage pit's edge (r 8.25) to the drum (r 75.0).
               The audience floor (answer 58) is BlackStone to r 66.6 in
               concentric rings with radial joints and a pale Stone band
               every 7.0; then a Grate channel, the concourse's Stone with a
               Brass line every 15 degrees, the arrival runner (BlackStone in
               Brass). Each stair well head: a brass nosing, a glass guard on
               all but its step-off side, a 계단 STAIRS sign. Inside a joint
               the concourse stops at the seam, the glazing's outer face
               (r 74.81), where the tower's lobby floor runs on at 0, and
               it stops at each tower lobby's floor outline (s4's
               design_lobby, answer 113 item 4), so the lobby's floor is the
               only floor inside it. A fill's strip lower than
               Kit.Detail.COPLANAR_SET (where an outline runs nearly along
               it) is left open, a crack flush to the eye, and counted in
               the floor's area check.
Drum           Drum01..06 (answers 15, 57; brief 56 items 12, 36, 39, 49,
               50): the glazing line at r 74.6, a bay every 3 degrees. In
               it, from the slab to the concourse roof's top (9.0, 30
               studs), the base in fluted Charcoal concrete
               (seoul_stadium_wall_base): per facet a kick to the piers'
               shoes, a fluted panel to 8.0 and a lintel over the
               openings. The panel is a back slab with ribs standing on it
               to the outer face, a rib under each louvre bearing and a
               groove between each pair, half the base's depth (four
               grooves a bay); the two middle grooves of each bay hold a
               white BASE_GROOVE line (Show runs). The concrete stops at
               each grade pier's faces and, on each bay line with no grade
               pier, round a recessed Charcoal core in a reveal (the roof
               edge's jointing); under the arch it stops a line's depth
               under the arch's underside. Glass only at the exits and the
               arrival (Entrances). Outside it the warm lit foot band (a
               BlackStone plinth, a Glow strip behind a stone lip) washes
               the piers and louvres, stopping round each grade pier's
               shoe.
               Six end screens (answer 106): sill, glass, head and a
               Stainless mullion a bay line in the glazing line over each
               terrace end's bays, from the terrace floor (12.0, 40 studs)
               to the ring beam, cut round the piers. Where the arch
               beam's top rises above the floor (GUST's screen 6, 234.1 to
               237 degrees, up to 12.8) the sill follows the beam's top
               and the glass and mullion stand on it.
Wall           Wall01..06 (brief 56, the user: "Wall carries the roof";
               items 49 to 56 and 60): the outer wall in fluted Charcoal
               concrete below the concourse roof, the roof's oak above it,
               dark bronze louvres, brass, and Tower white show lines.
               Piers: a bearing every 6 degrees from 0 (60), each 4 by 10
               studs on r 72.9 to 75.9, 3.6 studs proud of the base and
               about 4 of the louvres: a bronze shoe with brass bolt caps;
               below the concourse roof's top Charcoal halves and core in
               one lift, part of the base, the reveal reading as a flute;
               above it oak halves in lifts round a bronze core showing as
               a reveal, a bronze band in the reveal between lifts; the
               head running on beside the ring beam to its top. 55
               built: grade 22, exit 8 (either side of Exit01, 02, 05 and
               06), arrival 2, arch 8 (on the arch beam), joint 15 (on the
               joint beams). None at 252, 258, 270, 282 and 288, where the
               arch merges into the ring beam; Exit09 and Exit10 stand
               under the arch with no pier either side. Every kind mirrors
               about the arrival's axis (270).
               Louvres: 339 dark bronze blades (Palette Fin, the house's
               facade fins), 1.2 studs thick (LOUVRE_T), at the fins'
               pitch (four a bay), on a band set back 3 studs (r 73.91 to
               74.70), from the concourse roof's top (a joint beam's top
               over a joint) to the ring beam's underside,
               stopping a line's depth under the arch beam and standing
               again on it where it crosses, and stopping at the end
               screens' floor. Each piece carries a white LOUVRE_EDGE line
               on its inner edge face, its full height, the blade's
               thickness less Kit.Detail.COPLANAR_SET each side across.
               Band: the broad white BAND (item 51), 3 studs (BAND_H) high
               under the concourse roof's top (27 to 30 studs), a line's
               depth proud of the base's outer face, one strip a facet
               piece, unbroken past the exits and wrapping each grade pier
               (both sides and its outer face). It stops at the joints,
               where each tower's base ring carries the band on (33.4 Foot
               ring), and by the arrival against the arch beam, where the
               arch's line carries the light across.
               Ring beam: full round, 4 by 12 studs (the roof's edge beam),
               its outer face on r 75.6, 16.5 to 20.1 (55 to 67 studs, its
               top DRUM_TOP): oak lengths per facet with a bronze core at
               each bay line, a Stainless shingle cap with raised tiles,
               bare over each fork's bearing plate. Under its centre a
               white RING_LINE show line (item 55), a stud across, from
               pier face to pier face, stopping where the arch beam comes
               within the line's depth; 40 Kit.Light.Soffit on its oak,
               facing down, keep the warm wash on the oak below (item 60).
               Joint beams: one oak beam across each joint, r 72.9 to the
               seam (74.81), on the concourse roof (9.0) up to the tower
               ring's top (12.0, 40 studs), from the flanking pier's face to
               the other's (GalleryB's arch side from the joint's edge); the
               joint piers and louvres stand on it.
               Arch beam (answers 55, 99; brief 56 items 9, 43, 56): 4 by
               12 studs of oak on the arch line, the light gate's broad
               white ARCH_LINE under it (3 studs across, centred in its
               depth, one strip a facet).
               Its underside springs at 6.2 from the arrival-facing edges
               of GalleryC's and GalleryB's joints, clear of them through
               the glazing's depth (227.16 and 312.84 degrees, symmetric
               about the arrival's axis at 270; brief 56 item 67), and
               crowns at 13.5 over the arrival, level there; near the crown
               its top merges into the ring beam's underside.
               Fork saddles (brief 56 item 67): at 252 and 288, where a
               fork stands with no pier under it and the arch beam's top
               stays 2.24 studs under the ring beam, a bronze saddle fills
               from the beam's top to the ring beam's underside, the fork
               plate's length along it; the RING_LINE stops at its faces.
               At 258, 270 and 282 the arch beam meets the ring beam.
               Arrival piers: 264 and 276, in the archive portal jambs'
               place at their radius, from grade to the ring beam's top,
               tied to it by an oak tie.
Forks          WallForks<A><B>NN (seoul_stadium_wall_forks; brief 56 items 3,
               14, 42, 45): 45 forks, only under the roof's three mouth edge
               beams, none over a joint. On the ring beam at each pier
               bearing outside the joints, two oak branches (2.4 by 4.8
               studs, the roof's rib at 1.5 times) lean out to the edge beam
               over the next pier bearing each way, the mouth ends leaning
               outward like the roof's springs (at most 64 degrees from
               vertical, at the arrival mouth's SKY GATE end): 84
               branches, the 6 end branches whose landing falls past a
               beam's end faces not built. Neighbours cross at mid-pitch in
               42 nodes in the roof's style: a bronze plate on each face
               with brass bolt caps and oak tenon ends, packed bronze plates
               at the widest gaps (24 nodes). Per fork a knuckle shoe (item
               68): a dark bronze bearing plate on the ring beam's top,
               inside its width and the pier's, four brass bolt caps square
               to it, a bronze knuckle the branches spring from and a
               bronze socket on each branch's own axis and roll that its
               end seats into; on the knuckle an uplight housing
               (Kit.Light.GardenUplight, steady warm, lit from dusk by the
               sky's DayNight, as the roof's own uplights). Under the edge
               beam a bronze top shoe, wholly inside the beam's underside,
               takes the branches arriving over its pier: two cheeks either
               side of the slot the beam's light line runs on through, four
               brass caps, and the same knuckle hung upside down from the
               cheek on the branches' side to a socket on each arriving
               branch's axis (1.2 studs thick, else 0.8, else 0.6 where the
               thicker doesn't fit). A bronze tie (brief 59 item 5) runs
               through every crossing of each mouth, 1.2 by 2.4 studs (half
               a branch), in straight pieces from crossing centre to
               crossing centre in the plane of the diagonals: 45 pieces,
               each stopping on its node's branches with a bronze wedge
               each side, the node plates growing a tab where a piece's end
               stands past them, the packed plates under it split round
               it. Past each mouth's end crossings it runs on along the end
               chord to the tower's face (33 to 62 studs) onto a bronze
               shoe: a plate on the face with four brass caps and a wedge
               seat square to the tie. No light. Players may climb them.
Show runs      37 runs in this section (seoul_stadium_wall_fork_runs, last
               of its modules; brief 56 items 10, 17, 63), each a model
               tagged ShowFixture (VenueNames.Tag.Fixture) with ShowVenue
               hanmadang and ShowRun its id (SeoulShow.markRuns, from
               SeoulStadium.luau), every strip in it a flat Tower white
               part carrying ShowDomain and ShowSample.
               Forks: 6 runs, house.stadium.fork_line.001 to .006, one per
               mouth per branch family, in the roof edges' mouth order
               (NeedleGust, GustSkyGate, SkyGateNeedle), the through
               branches rising counter-clockwise, then the stopped ones.
               Each is a model WallForkLine<A><B><Ccw|Cw> of strips along
               both faces of every branch piece, clear of its sockets
               (samples a run to be confirmed: foot to top, branch by
               branch, a branch's two faces sharing one).
               Wall lines (items 50 to 52, 55, 56, 58;
               seoul_stadium_wall_lines' naming contract): 31 runs,
               house.stadium.<role>.NNN, each a persistent model
               WallLine<Role><NN> holding one strip a sample. base_groove,
               band, louvre_edge, ring_beam_line and inner_pier_line: 6
               each, one per rig sector (60 degrees, numbered clockwise
               from the arrival at 270; a bearing on a boundary is the
               clockwise sector's), samples clockwise from the sector's
               counter-clockwise end, then up. arch_line: 1, clockwise
               from its counter-clockwise spring. Strips: base_groove 136,
               band 183, louvre_edge 345, ring_beam_line 129, arch_line
               27, inner_pier_line three a pier (90). The towers' base
               rings carry 9 more (33.4 Foot ring).
               SeoulPlan.Stadium.Show ({Venue, Runs}) lists them, the
               forks first, and ArchDomains holds their domains (radius
               1), exported after the rig's in
               SeoulShowPlan.Production.ArchDomains (33.3 Show data);
               SeoulRoom ranks them after the towers'. White only: they
               keep their built Tower white in every frame of the show, and
               from dusk outside an event they breathe (33.3 Show look).
Concourse      Concourse01..06 (answer 18): the roof, 8.0 clear to its top at
               9.0, from the inner fascia (r 67.0) to the glazing: a Charcoal
               soffit with a recessed Glow cove and a Kit.Light.Soffit every
               fifth bay (24); the fascia clear of trim from 8.0 to 9.0 (s3's
               washes); the 2 surviving perimeter columns in board-formed
               Concrete (the others stand on grade piers' lines, omitted).
               InnerWall01..06 (answer 56; brief 56 items 7, 38, 58): the
               glazed inner wall just outside r 67.0, slab to soffit, in
               dark bronze-framed bays (a dark kick; a fluted Charcoal
               base, its ribs flush with the wall's crowd face over a
               recessed core, up to a brass sill at the house
               balustrade's height; glass; a bronze transom at the exits'
               door head; glass; a bronze head rail under the soffit), a
               bronze mullion on each vertex no pier stands on; cut on
               every entrance's path and round every stair well head, each
               cut framed in bronze posts and a bronze head. Oak stays only
               on the piers. 30 inner piers, one opposite an outer pier
               where the lanes allow: 3 by 6 studs, r 67.0 to 68.8 (the
               inner face on the fascia's plane), slab to 8.0 under s3's
               washes, a bronze shoe with brass bolt caps, three oak lifts
               over bronze reveals and a bronze head plate; on its crowd
               face a white INNER_PIER line facing the audience, one strip
               on each oak lift (Show runs), a line's depth proud, so that
               far inside the fascia's plane, below the washes.
               The other 30 bearings stay clear: 16 in the well-head and
               joint lanes, 12 in the joints' clear arcs (78, 84, 96, 102,
               198, 204, 216, 222, 318, 324, 336, 342), and 264 and 276 in the
               arrival's lobby. At an open-wall exit the inner opening runs
               on to its pier, the pier its jamb. Answer 80: at each
               concourse well (60, 180, 300) it
               opens over the well head's arc plus a 12-stud lane at each
               end (from the head's guard to the wall), so the head stands
               across the wall's line with open floor on both sides; the
               arrival's cut is its path widened to its well's head plus a
               12-stud lane each side.
Joints         GalleryA (90), GalleryB (330), GalleryC (210) (answers 88 to
               91; the keys stay the galleries'): where each tower stands
               against the drum. Which tower stands at which follows the
               towers' data, each at the bearing nearest its centre (answer
               109: NEEDLE at 90, SKY GATE at 330, GUST at 210). One opening
               from the exit before its bearing to the exit after it, 17.15
               degrees either side (147 studs at the seam), open to 8.0. No
               glazing, no doors: an oak post at each end where that exit's
               frame stood, an oak head bar and a brass threshold on the
               seam. Inside it there is no glazing and no foot band. Over it
               (brief 56 item 34), at the tower's ring top (12.0, 40 studs)
               over s4's double-height lobby, the wall's joint beam carries
               five joint piers up to the ring beam, with no fork above;
               between them the end screens fill the bays over each terrace
               end, the louvres only the bays between the two screens. The
               tower ring's beam butts the joint beam at NEEDLE's and
               SKY GATE's ends (GUST's stops on its end line). The archive's
               bronze portal jambs stand free in the shared lobby.
               The two exits inside keep their records and their 출구 EXIT n
               signs, hung under the head bar on their axes, signed both ways.
Entrances      Arrival (270, answer 14), 14.7 (49 studs) clear, glazed
               sliding pairs parked open: the double-height portal under the
               arch beam, between the arrival piers (its jambs), with a
               canopy signed 한마당 CONVERGENCE toward the boulevard and the
               lit lobby (a Kit.Light.LobbyCeiling, totems 무대 STAGE and
               출구 EXITS). The frames in the glazing line (posts, door-head
               transoms and head bars) are oak (brief 56 item 36); the
               mullions, doors and tracks bronze.
Lobby          The arrival lobby's ceiling (d2's settlement), 93 parts in
               Arrival: the G hall's walnut slats (Palette Walnut, the
               LiftHallWalnut swatch; Kit.LiftHall's ceiling section, 0.3 by
               0.6 studs, 61 across the portal's 14.7 at its rule's 0.80-stud
               pitch) running in along the passage under a dark backing
               (Palette Hood, the LiftHallBacking swatch; BACK_T 0.05 studs),
               Kit.Detail.COPLANAR_SET under the soffit, from the inner
               wall's outer face (r 67.17) to the glazing's inner faces;
               open over the cove (r 70.11 to 70.91), clear round the lit
               panel's hangers by Kit.LiftHall.REVEAL. Decor, no shadows;
               the panel and its light hang under it, the slats' underside
               at 7.80.
Exits          Exit01..12 (answer 64) at 15 + 30(n - 1) degrees: one clear
               5 m (16.67-stud) opening each, no middle column, glazed sliding
               pairs parked open (always walkable), framed in oak, the door
               head 3.6, a dark panel signed 출구 EXIT n on both faces;
               attribute RouteId. At an open-wall exit the parked stacks
               stand inside its flanking piers' shoes.
               Exit03, 04, 07, 08, 11 and 12 open into the joints (above).
DJ platform    Stage (r 12.0): a faceted BlackStone base, the PolishedBlack
               deck (2.2 to 2.5) and the parapet with a Brass cap line. One
               deck opening inside r 7.0 (s5's spiral stair, the only way
               between the stage and the pit, winding round a solid concrete
               core the deck closes over), trimmed in brass; a glass guard
               round it on every side but the step-off. Reveal01..10: the lighting reveal, a recessed
               Glow strip in the parapet's face, six facets a station.
               Counter01..10, 36 degrees apart from 90: Fin bronze edged in
               Brass, a Glow task strip (parts TaskLightNN), a console with
               LED white screens. Both carry Station; counters FacingYaw.
Sources        studio/context/seoul_stadium.py (the facade) over
               seoul_stadium_floor, _drum (+ _wall_base, the fluted base,
               and _drum_checks), _entrances (+ _entrances_checks,
               _innerwall and _innerwall_piers), _lobby, _stage, _wall (+
               _wall_piers, _wall_beams, _wall_louvres, _wall_band, the
               band and lit grooves, _wall_strips, the white strips
               written run by run, and _wall_checks), _wall_forks (+
               _wall_forks_geom, _wall_forks_knuckle, _wall_forks_ends,
               _wall_forks_tie, _wall_forks_checks and
               _wall_forks_tie_checks) and _wall_fork_runs (+
               _wall_line_runs,
               the wall lines' publisher, shared with the towers), in that
               build order, with _dims (shared values), _wall_dims (the
               wall's shared values), _wall_lines (the white lines' naming
               contract: roles, sectors, run ids, models) and _wall_grid
               (the pier table by bearing: kind, exit, joint, foot), _joints
               (the joints' geometry and checks), _geom,
               _parts and _checks (which reads Kit's values: kit_number,
               kit_detail); generated into SeoulPlan.Stadium
               (SeoulPlanStadium and its pages, never hand-edited); built by
               SeoulStadium.luau through
               SeoulRows.build; names in SeoulNames.Stadium.
Interfaces     Stadium.interfaces (plan studs): washR, washZ0, washZ1 (s3's
               washes), drumTop, finR, glazingR, slabBottom, deckTop,
               deckBottom, deckOpeningR. Stadium.entrances: GalleryA, B, C
               (kind joint), Arrival (grand), Exit01..12 (exit).
               Stadium.omitted: column .017 and fascia .059 to .062 (the
               arrival portal), the 12 exit-axis columns, fascia .021, .022,
               .047, .048, .073 and .074 (the joints), the columns on grade
               piers' lines (brief 56 item 13) and the arrival's two portal
               jambs, its piers in their place (item 37). Openings cut from
               peers: s3's seoul_production.riser_boxes (required: without it
               the section stops with an error), and s5's
               seoul_below.stadium_heads (required: the wells, the arrival
               well, the deck's openings and their step-offs; without it no
               stadium module builds and the checks give one FAIL naming
               seoul_below.stadium_heads). The towers' side of each joint
               (face, terrace ends, arch spring points) is s4's
               seoul_towers.joint, used when present, else s4's values
               (GUST and SKY GATE mirrored by answer 109) in
               seoul_stadium.py printing PROVISIONAL lines. Each tower's
               lobby floor outline is s4's
               seoul_towers_lobby_design_plan.design_lobby(ctx, name) per
               tower name, used when present (the slab is cut under it);
               while that module is not here the seam alone stops the slab,
               printing a PROVISIONAL line, and the module here without
               design_lobby raises.
Checks         seoul_plan.py prints: every s2 archive id built or omitted, the
               part budgets, no coplanar overlap, no interpenetration, the
               lanes round the well heads, the deck's openings inside r 7.0;
               the inner wall's nearest part at least 12 studs off each
               concourse well's head; per joint its half-angle against s4's,
               its arc clear from the concourse to the seam up to the house
               door height but for the jambs, a 12-stud lane on its bearing
               and on each of its exits' axes into the lobby, and no part but
               the jambs below the ring's top in the tower's ring outline
               (base and foot ring) or its crescent (s4's lobby between the
               seam and its face), and no slab row at the lobby floor's z
               overlapping its outline by more than Kit.Detail.COPLANAR_TOL
               squared (no result while s4's lobby module is not here); a
               walkability line per stair head
               (the concourse wells, the arrival well, the deck's spiral
               stair) with its least
               clearance: nothing standing from the floor to the door height
               (10 studs) within 12 studs of a well head's guard (6, the
               aisle, on the deck), the step-off side clear 12 studs out, and
               the ring round it clear of every part and other opening, each
               line naming the other sections whose parts it counted; the
               lobby ceiling's slat section and pitch (Kit.LiftHall's), its
               light unobstructed and its headroom. The wall's (brief 56
               item 26): every pier the grid builds built, the counts by
               kind and the bearings not built; no pier, louvre or beam in
               an exit's, the arrival's or a joint's clear width below its
               head; a 12-stud lane on each exit's and the arrival's axis
               from the concourse's inner edge out past the wall; every
               louvre inside its set-back band; every wall model at most
               1,000 parts and the total against the wall's own budget line
               (item 30), by component, reported against item 18; no
               coplanar overlap or interpenetration among its parts. The
               forks': their counts; every socket on its branch's axis;
               every bearing plate inside the ring beam's top and the
               pier's width, its caps square to it; every top knuckle
               hanging from its shoe, every top shoe inside its edge beam's
               underside, its caps square to its bottom and on a cheek;
               each shoe touching its mouth's edge beam, reaching into it
               at most JOINT_TOL, and within its published reach of its
               landing; every top row clear of the beam's light line,
               fills and uplight housings, and of the space below each lit
               face; the tie through all 42 crossings on its axis, its ends
               inside the node plates, each end run's shoe on its tower's
               face (its caps square and seated), no tie, node plate or
               pack row interpenetrating or sharing a face plane with
               another, the tie clear of the white strips, uplights and
               the roof's light lines and lit faces; the forks' own budget
               line. The runs': each fork and
               wall line run against seoul_show_runs, its model, every
               strip Tower white and LIT with its run's domain and its
               place as its sample, each model at most seoul_plan.CHUNK
               parts. The inner piers: none in a lane, a joint's clear arc,
               a cut or the arrival's lobby, each outside the fascia's plane
               and under the concourse's clear height; their lines one run
               a sector, every standing pier lit, each strip on the crowd
               face at most a line's depth inside the fascia's plane and
               under the washes.
               Tests: studio/context/tests/seoul_stadium*_test.py.

33.3 PRODUCTION (s3)
--------------------
The eight production compounds with their 25 m pylons, the overhead rig and
every show fixture as data, one for one from the archive. The contract is
docs/detail-notes/seoul/production.md.
Files          studio/context/seoul_production.py (section, checks, client,
               riser_boxes for s2's slab, rig_envelopes for s4,
               spine_lines for the roof, sector_of) with
               seoul_production_checks, _client, _rows (the write order),
               _compounds (ladder_rows, shared with s5's riser well),
               _rigtable (the Rig table), _rings (the ring sections and
               house rings), _rig, _spines, _fixtures and _strips (.py). Generated: SeoulPlanProduction
               (pages SeoulPlanProduction1 and 2) and DalbitShared/
               SeoulShowPlan. Constructors: SeoulProduction.luau and its
               music zone SeoulProductionSound.luau. Tests in
               studio/context/tests/: seoul_production_plan.py,
               seoul_production_<compounds, fixtures, rig, rings,
               spines, strips>_test.py; and
               studio/club/tests/show/seoul_manifest.luau.
Tree           Workspace.DalbitSeoul.Production, 11,530 parts:
                 Compound01..08  Atomic: Ground (pad, plinth, riser hatch),
                                 Fence, Cabinets, Pylon, Ladder, Gate
                 Frame           Atomic Footings, Columns, Beams, Trusses,
                                 Hangers, Rings, RingLines, CrossMembers,
                                 PaSteel
                 Rig             the Atomic show rig: group models ring,
                                 pylon, drum and led, each holding one model
                                 per fixture named by its BindingKey
                                 (Head001, Wash001, LedStrip001)
                 Sensors         a model per rig_sensor (12) and
                                 perimeter_monitor (24), tagged SeoulNonShow
Rig            Six portal megacolumns founded at grade. SKY GATE's two
               (003, 004) carry its collecting beam 002 on head blocks up
               to the beam's top flange; NEEDLE's and GUST's beams are gone
               (answer 137). NEEDLE's and SKY GATE's columns and SKY GATE's
               beam stand exposed in front of the towers' glass (EXPOSED,
               answers 117, 118; rig_envelopes marks them Exposed). The
               three radial trusses are the roof's spines: each ends at its
               seat, a bronze shoe on a tower's drum-side face, SKY GATE's
               on exposed beam 002 (the roof's spring; PROVISIONAL until
               the roof: the beam's face, the design tower's outline, else
               the truss's own end), re-panelled to it with
               every archive member kept. Five rings (brief 43 answers 15
               to 20, seoul_production_rings): the archive's three, each
               section 1.8 times the archive's (THICKEN), grown down
               from its kept top and across from one kept face: the
               production ring outward from its inner face (the PA hangs
               inside it), the others inward from their outer faces. Two
               house rings (house.rigging.outer_annulus.001, 002, mid
               radii 116.5 and 140.25 studs) keep the archive's outermost
               spacing from the thickened production ring, with its section
               and heights. The rings and their units keep FIXTURE_CLEAR
               from the PA and the compounds, except the secondary ring,
               which carries the PA: its hangers and modules may come to
               2.6 (answer 20). Fifteen bronze hangers hang them from the spines,
               their tops at the archive's heights (the production ring
               plumb from the trusses' inner ends, the others raking from
               them). The cross members end at the thickened rings' faces.
               The PA hangs stay where they are. Contract: production.md
               "Spines".
Players        Each compound's gate is a working swing gate any player opens
               (the house's Walls.swing, sound Flush). Each pylon's ladder is
               climbable (a part per rung, 57 rungs, no TrussPart) to two
               walkable landings. The riser hatch stands propped open inside
               the fence over the well down to s5's L1 technical level.
Fixtures       364 rows: 72 heads (24 pylon, 16 on each of the three head
               rings), 72 lasers (48 on the pylons, 6 a pylon, and 24 on
               the rings; the 12 aimed at the walls hang on the outermost
               ring), 24 LED bars, 8 haze, 124 speaker modules, 24 drum washes, 10
               platform reveal ids (s2 builds them) and 30 LED strip runs
               (one per ring per sector). Ring units hang under their
               rings' thickened undersides. Ring heads keep their numbers with
               gaps: Head025, Head073 and Head121 plus 3k, k = 0..15, at
               azimuth 270 + 22.5k on each ring. Lasers Laser029..060 are the
               pylons' added four each: two Wall (lower lens, fans clear of
               the other pylons' landings by bearing) and two Speaker (upper
               lens, aimed at a line array on pylons n+3 and n+5); Laser061..072
               are Down. Laser rows carry Aim, Fan, Rise, Reach and AimSpeaker,
               sentinels on other families, and the client table has LaserWall.
               Stadium (but Counter01..10 and Reveal01..10), Roof and
               Production.Frame are part locked by the structural flag. Each has a
               stable Id, a Group (ring, pylon, drum, platform) and a Sector
               1..6: 60-degree arcs clockwise from the grand entrance, bounded
               by the three radial trusses and their mid-lines. Lights, beams
               and emitters are built dark until the show runs, except the
               LED strips (built steadily lit; the show drives them, "Show
               look" below), the Tower white lines under the rings (built
               steadily lit in Frame's RingLines chunk; while the show runs
               StadiumStrips moves and tints each with the side strip beside
               it) and the Tower white strips on the megacolumns (always lit).
               Fixture models
               carry FixtureId, FixtureFamily, FixtureGroup and FixtureSector;
               strip parts ShowDomain and ShowSample. SeoulProduction.luau
               marks the rig (VenueNames Tag.Rig, Attr.Venue) and each LED run
               (Tag.Fixture, Attr.Run) through SeoulShow.
Show data      SeoulShowPlan.Production: Fixtures, Zones (floor, sector.1..6,
               pylon.1..8), HeadLimits, HeadRest, Spots, SoundPoints and
               ArchDomains (seoul_show_runs.client_domains; 76 rows): the
               30 LED runs, radius a share of the widest ring's mid
               radius, then the stadium's 46 runs, radius 1, group
               stadium: the forks' 6 (fork_line), the wall's drum and arch
               lines (base_groove 6, band 6, louvre_edge 6, ring_beam_line
               6, arch_line 1, inner_pier_line 6; 33.2 Show runs), then
               the towers' base rings' (tower_ring_band 3,
               tower_ring_louvre 3, tower_ring_groove 3; 33.4 Foot ring).
               The towers' own 17 lines stay in SeoulPlan.Towers'
               ArchDomains. SeoulRoom ranks the rig's sector groups, then
               the towers' 17, then these 46 in their order. The manifest
               builder
               SeoulManifest (studio/club/client) emits the heads only. The
               venue id is hanmadang; its entry is
               Kit.ShowVenues.hanmadang.
Spots          Counters (10, in plan azimuth order: Station, Stand) and
               Approach (from the deck's centre opening to each Stand) for
               the DJs; Floor for the crowd (an annulus round the root, InnerR
               40 to OuterR 221.333, less 32 exclusions: the eight fenced
               compounds and 24 monitor masts); Entrances and Exits (s2's
               keys); Zone (the venue's box). SoundPoints: 18, Pylon01..08
               and Pa01..10, each hang's centre and aim.
Sound          SeoulProduction builds the stadium's music zone last, through
               SeoulProductionSound: the Atomic model Production.Sound holds
               one AudioPlayer, named by the Hanmadang zone's
               Kit.Sound.Placed sound (the zone is Kit.ShowVenues.hanmadang's)
               and wired to an AudioEmitter on a hidden carrier at each of the
               18 SoundPoints, named by its point. Each emitter rolls off by
               the zone's Placed row (its mode, near and far). The player
               carries Kit.Sound.PlacedZoneAttribute, then the tag
               Kit.Sound.PlacedTag, so DalbitSound's placed zones play it. A
               missing input warns and builds no music.
Show look      Client-side, on each client's RigStadium (briefs 44 and
               46), RigSession's drive for a rig with no ClubRig, values in
               Kit.ShowVenues.hanmadang's Beams and Haze.
               Mostly colour, white on hits: violet, red and blue, one accent
               at a time across the stadium, through the room frame's accent
               and roles and VenueColours, for heads (their lenses and base
               Displays too, each at LED_DIM * (1 - the head's level)),
               cones, floor patches, laser beams, strips, bars and tower
               lines (not the stadium wall's runs, white only: below), on
               BASELINE and under reduce motion too. The heads go
               white on the frames the lasers do (an accepted stab or
               heartbeat), the strips on an accepted arch flash (the room's
               strobe strength). Each head's light is a Beams.HeadAngle cone drawn
               ECLIPSE's way: a core and a wider glow Beam (FaceCamera on, Beams.
               ConeBrightness, the glow with the smoke texture). The head's level
               is pressed so rests read and peaks keep their colour (core
               transparency Beams.ConeRestT at ConeRestLevel, ConePeakT at full
               and over, the glow's at ECLIPSE's ratio to it). Each fades with the
               ConeFadePower of the length left, over ConeSegments segments, to
               nothing at the far end, its width growing only up to
               ConeWidthCapLength, and dims to ConeCloseMin (in ConeCloseSteps
               steps) as the camera comes from ConeCloseFar to ConeCloseNear of
               it, leaving its pool alone. They sit on a client
               carrier outside the rig, with one soft pool where the lens axis
               lands: one flat Beam quad
               on a see-through part, unlit and additive, showing PatchImage
               (the user's uploaded white radial gradient, which fades to
               nothing at its rim) tinted the head's colour, an ellipse along
               the lean, uniform PatchT at a full level. With no PatchImage
               the cones draw no pools, warned once. A pool lands only on upward faces (ConeShape.
               LAND_MIN_NY, a slope up to 30 degrees); on a truss's or the
               podium's side it hides and the cone still stops there. The
               built core and glow strips and the heads' SpotLights stay off
               while the cones draw (StadiumCones, ConeShape). A cone has one
               length, the least of ConeReach, its far ring's lowest point's stop
               PatchLift over the plan's floor and, with a hit, its stop on the
               plane of what the axis hit. So the far ring never reaches the
               floor's surface at any tilt, streamed in or not, and a leaning
               cone may fade out above the floor. Outside patterns, at most
               Beams.HeadLitShare of the 48 overhead ring
               heads are lit at any instant (StadiumHeadCap): each azimuth
               holds one standing down when the show would light more, on a
               different ring from its neighbour, a few moving each bar on
               the song's beat with a fade (HeadRestFade), so it never pops
               and never reads as a flash. The pylon heads aren't counted.
               While the pattern slot holds the heads, every head is lit as
               drawn, with no cap and no flash boost (StadiumRig.slotHeads);
               the cap resets as the slot hands them back.
               The 30 LED strip runs, the 24 LED bars' lenses, the 10
               platform reveals (every part of a Reveal model, each a child
               of the Stadium section, found by name) and the rings' underside
               lines (every part of Frame's RingLines chunk, found by name,
               each on the sample of the side strip nearest it: UndersideMap)
               take ECLIPSE's one LED
               path (StadiumStrips over ClubRigLed.show; RoomLed on a bus of
               the session's own): one room domain a run and a ring domain
               each for the bars and the reveals (SeoulRoom), each part's
               Transparency its sample's level while the frame has a room
               row, else the wall's own patterns on the level (the frame's
               energy over its running peak for the track, eased over
               LED_SMOOTH: VenueLevel, ClubRig's meaning); steady at LedPeak
               under reduce motion. On each hit they lift (VenueLevel.hit,
               StadiumStrips.write): with a room row each accepted strobe holds
               every level at least LED_PEAK, with none each beat of the heads'
               grid takes the pattern's level past LED_KNEE as far as the section
               is loud, easing off over LED_SMOOTH, at most Flash.MaxRate a
               second. Their Color is the frame's accent in
               ColorSteps steps (StepTint, the halo's rule too), and white on a
               hit, reveals too.
               With no room row, or one alike on every run (the runs' means
               within FlatSpread, as the aurora, drift and counter_rotation
               path fields paint), the 30 ring runs (and their underside lines)
               play patterns of their own in place of the wall's (brief 57,
               StadiumLedPatterns, Kit.StadiumLedPatterns), on the track's
               energy step (EnergyStep, the lasers' own, through
               StadiumLedSeams): calm parts a slow, dim chase round each
               ring (odd rings clockwise, even ones the other way) or a
               ripple from the innermost ring out and back; the groove alternating odd and even sectors, a sweep of
               the six sectors round the bowl or the chase, on the beat; a
               build the same and the ripple, faster at each build step; a
               drop a unison hold for its stretch's first PatternBars bars,
               then the groove's patterns in turn twice a beat, never the hold again,
               each drop hit flashing every run to LED_PEAK together. The
               pattern changes every PatternBars bars, on a bar line, in a
               fixed order. Each run flashes at most Flash.MaxRate a second (a
               rise from the rest to halfway to the peak within a frame,
               FlashGuard's per-emitter limit; a refused one waits). A track with no logged analysis keeps the
               wall's patterns, warned once. Reduce motion, a room row whose
               runs differ and a staff cue show as above, never the ring
               patterns; the bars and reveals keep a flat row's levels. With no room
               row a hit outside a drop lifts the bars and reveals, not the
               ring runs.
               Every ShowFixture-tagged run of the venue is taken as it
               streams in, wherever it stands; a run whose domain has no
               fixture stays as built, warned once. With no music everything
               goes back as built, but for the stadium wall's runs from dusk
               (below).
               The stadium wall's runs (RigStadiumSetup.stadiumRunsOf: the
               Production.ArchDomains rows outside the rig's sectors, so
               the forks' lines, the wall's lines and the towers' base
               rings' lines; brief 56 items 53 and 69) are white only: they
               take the show's levels and keep their built Tower white in
               every frame (StadiumStrips' white). The towers' own 17 lines
               and the rig's strips keep their tint. Between shows they
               breathe (items 57 and 69): from dusk (the sky's SkyLit at the
               garden uplights' hour, Kit.Atmosphere.DayNight's
               GardenUplight, RigStadiumSetup.duskOf), with no staff cue,
               while the venue's event (VenueEvent, Event_hanmadang) is off
               or no music plays, StadiumStrips.breathe holds them at
               Kit.StadiumBreath's level, Low to High and back each Period
               seconds in Steps steps, on workspace.DistributedGameTime so
               every client breathes together; under reduce motion it holds
               at Low. Otherwise (by day, during an event with music, or
               under a staff cue) StadiumStrips.endBreath gives them back to
               the show, and with no music by day they stay as built.
               The 24 drum washes follow ClubRigPars (StadiumFixtures): each
               lens's Transparency and its ClubPar SpotLight's Brightness by
               a breath from HALO_GLOW_MIN to full with that level, in the
               frame's wash colour; steady at HALO_GLOW_MIN on BASELINE and
               under reduce motion. Lit, each light's Range is the venue's
               Beams.WashRange, past the floor; released, the built one.
               The level follows ECLIPSE's rule (VenueHeadLevels): Event during
               the stadium's own event (VenueEvent, Event_hanmadang), Rave on its
               hard tracks, and it picks the head flashes' FlashBoost, on a
               BASELINE flash or a scene's accepted hit (the cone beams' Brightness
               and Transparency carry it, and the heads' lenses and Displays
               take that level; levels only, no new onset), and the
               lasers' look (below). The bowl's haze takes the wash, toned by
               Rave.Haze.Tone, and the glowsticks in the bowl take it too
               (VenueStickWash on the venue's Configuration; StickColor reads the
               venue the player is in).
               The DjFront lights, one per DJ stand under Set01 and Set02
               (StadiumDjLights), follow the stage the server publishes
               (Kit.ShowVenueAttr DjSet and DjStand on the venue's
               Configuration; StadiumDjStands maps a light to its stand): the
               playing stand plays as ECLIPSE's DJ front light (ClubRave.dj on
               the heads' levels: DjBrightness by its level, the accent while it
               takes it, else white); the active set's other stands are dark;
               the idle set holds white at built Brightness times
               Djs.IdleFront. With no stage published every light plays. As
               built under reduce motion, with no music or track and on
               release. A staff dark cue holds them at Brightness 0, in each
               state, one streaming in too; cleared, they play.
               The 24 LED bars' strobe lights (StadiumStrobes) follow the bus's
               strobe, or a staff cue's lit in its place. With Families.Strobes
               on, a drop's first DROP_TIME seconds flash them under a room row
               too (ECLIPSE's room row wins there), and where the strobe is nil
               the level's beat flashes (Rave, Event) do as well; each Flash.OnSeconds
               seconds, room and own flashes together spaced by Comfort.flashRate.
               Off under reduce motion and with no music.
               From a peak drop's lead through the ease after it, MomentPools
               heads of the innermost ring, evenly round, aim by the moment's
               shape at floor level, inside the floor's edge (the Beams'
               MomentRing and MomentAir), in the cones' level, whatever the scene
               gives (StadiumMoments, ECLIPSE's ClubRave.momentAim), and every
               other head goes dark and fades back over the ease. Their pools
               land MomentPoolWidth long at MomentPatchT, so the crowd sees a
               ring of pools with dark floor between them; a staff cue wins.
               The 12 rig_sensor and 24 perimeter_monitor lenses (StadiumFixtures,
               under the Sensors model beside the rig, each streaming whole)
               take the frame's wash colour at LED_DIM * (1 - the level), with no
               floor, so they sink in a quiet scene; steady at HALO_GLOW_MIN under
               reduce motion, at LED_DIM under a dark cue or with no music, and
               as built on release.
               A Play check forces a scene with the rig
               model's attribute named Show.ForceScene, set on that client
               (RigStadium); cleared, the plan plays.
Rings          The five top rings ripple on each client (StadiumRings over
               RingRipple's maths; Kit.ShowVenues.hanmadang.Ripple; brief 46 item
               77): each stays flat and level and falls from its built height,
               the top of its travel, by Travel / 2 * (1 - cos(2 pi (phase - i *
               LagCycles))) * envelope, i counting rings inner to outer by radius.
               Phase and envelope are pure functions of the song position, so
               every player sees one wave, on a seek and a late join too: per
               track, once, in memory, its downbeats walked (ClubBeat) adding each
               bar's rate, from the saved energy at its downbeat (EnergyCalm to
               EnergyHigh: CalmBarsPerCycle to HighBarsPerCycle). The rings ease
               down over a song's first EaseBars and up over its last. A shown
               drop moves at most SlewMax a second, which only a seek or a skip
               meets. Reduce motion holds every ring at the top. What rides: ring
               steel, underside lines, LED strips and bars, heads, ring lasers,
               the cones' carriers, all in StadiumRig's one BulkMoveTo, under
               every cue (STROBE BURST too). Each part is picked by its plan
               row's Mount or its Frame SourceObjectId, never by group: the 60 PA
               speakers are in the ring group, mounted on their hangers. The 15
               hangers stretch with their tops fixed, saddles still. Each of the
               36 cross members runs between its two rings' current heights. Each
               of the 10 PA carriers slants from its inner end on the secondary
               ring to its outer end on the still PA hanger, and a ram lies beside
               it: a fixed bracket on the bar's still end holds a matte black
               sleeve, a ring bracket on the band's outer face above the LED strip
               holds a stainless rod, and both turn on the line between the two
               brackets as the rod slides in the sleeve. No part changes size, and
               a build without rams runs the same. PA hangers and modules, the
               rams' fixed brackets, sensors and roof steel stay. A head tilts, past its slew,
               so its beam crosses the floor where it did. A ring laser's pitch
               takes atan(tan(pitch) + drop / D), D its plan run to LaserWall, so
               it crosses the wall where it did and never under its top; its built
               origin stays the aim's, a rebind included. BeamLimit lowers each
               band by its ring's drop. Nothing replicates: the server's parts stay
               at the built height. A part leaving goes back as built, so a part
               returning is at its built frame, and rejoins its ring next frame;
               no music and release restore every frame and size.
Lasers         One laser system on both venues: LaserSystem owns binding,
               level, colour, width, brightness, the lens, going dark and
               handing back; BeamCast casts a beam and places its end; the
               aims come in from LaserAims (ECLIPSE's club sweep, rave and
               room frames) and LaserFan (the laser engine's lasers: the
               stadium's, and ECLIPSE's once live). ClubRigLasers is the
               thin forward ClubRig requires.
Stadium lasers The laser engine draws them in every phase (brief 51:
               BASELINE, the room's scenes, between tracks, reduce motion);
               the room's laser rows draw nothing (the stadium's room has no
               laser projectors). SeoulRoom gives the room a LaserHost over
               LaserVenueInput.stadium (the plan's laser rows through
               RigRows, partners by Rig.Mirror's Round rule, the plan's
               Anchors, each lens's span from the Beams' scan windows): it
               builds the venue's record once (LaserEngine.rig, on the first
               room compile; no cast) and compiles the playing track
               (ECLIPSE's engine: ECLIPSE lasers below). The room's flash plan
               takes the engine's onsets in place of the laser rows'
               (RoomConfig.laserOnsets), so the room's laser gate is the
               engine's flash gate. Outside intro and calm each laser fires
               in bursts on the beat (LaserFire, Kit.LaserEngine.Engine.Fire):
               a burst lasts at least HoldFrames frames (FramesPerSecond) and
               fills OnShare of its gap, never faster than the flash limit; a
               drop's first bar goes as fast as PeakHoldFrames allows (beat
               halvings and PeakDivisors' thirds and sixths), and the strobe
               lattice and the room chase hold the same least on-time (brief
               76 items 24 and 25). Each frame StadiumLasers evaluates the
               engine at the song's beat (the track's beat map), with the
               player's reduce motion, the room's laser gate (none accepts a
               flash with no room) and the staff's force (STAFF LASERS'
               LaserLevel and LaserAt, LASER SWEEP's Kind and At:
               StadiumLightsCues.laserForce over LaserForce.read, read again
               only on a press). StadiumRig writes emitter i's beams on the
               laser named by its id: each frame it first casts every beam of
               every laser not already dark (LaserFan.castEngine), then shows
               them (LaserFan.showEngine), so the hit test runs before a beam
               shows (brief 51 item 92). A beam that meets the rig's Frame or
               a pylon's Compound ends there and stays lit (brief 55 item 8).
               Only a drawn ray that dips under the crowd clearance over the
               floor (LaserHeadroom.dips) darkens that laser and its mirror
               partner until the engine's next shape (Out.epoch; LaserLatch);
               a shape whose lasers all go dark warns once, naming the shape
               and venue. A bound laser no emitter
               names, and every laser with no engine frame or under a dark
               cue, is dark. A beam aims along its world direction; a
               ring laser aims from its built origin lowered by its ring's
               drop to the beam's target, held under its own ring's band
               (BeamLimit.under). A beam a still-aim pattern figure draws
               rides its ring (BeamOut.ride): its target drops with the ring,
               so its direction holds in the ring's frame (LaserFan). It casts from the lens at most
               BeamLimit.reach long (the dry zone's diameter and the floor to
               ZTop: the bowl's longest line) and stops at its first hit: any
               part outside the rig, the rig's Frame, a Speaker fixture or
               another pylon's Compound; its own pylon's speakers and
               Compound and the rig's other fixtures don't stop it
               (StadiumLaserStops). Only where the cast hits nothing,
               BeamLimit stands in for what isn't streamed in (the roof's dry
               zone, the floor, the rings' bands lowered by their drops). A
               beam passes through anyone in its way. A still beam recasts
               every ConeRefresh seconds. Its colour is its role in the
               track's pair (VenueColours.laser: hero, accent or white on a
               hit), its Transparency the level's LaserT at its bright, its
               Brightness the Beams' (LaserBrightnessColour while it shows a
               colour), its width the room's LaserWidth times the Beams'; at
               Rave and Event the level's LaserT and LaserWidth
               (LaserFan.looks). A lit beam in an accepted flash is the
               heads' white hit (VenueColours.engineHits). The lens follows
               its beams by ECLIPSE's rule (dim by the brightest lit level,
               the accent while a lit beam shows a colour). The venue's
               Show.Families.Lasers off keeps them dark, warned.
ECLIPSE lasers The laser engine takes ECLIPSE's lasers over only while Kit's
               Booth and Walls sets are both Live (LaserVenueInput.eclipseLive,
               brief 51 item 83, brief 55 item 5; both are). Off, ECLIPSE keeps
               the stacks' sweep and builds no LaserHost. Live, the build puts
               the twelve lasers in the rig's EngineLasers group
               (BuildNames.Rig.EngineLasers, Build's ClubLasers) and no Lasers
               group, and EclipseRoom
               gives the room a LaserHost over LaserVenueInput.eclipse (the
               plan's booth 4, walls 6 and the two stacks through RigRows,
               ids RigRows.eclipseId: Booth1-4, Walls1-6, Stacks1-2; partners
               by the plan's Across pairs, the stacks' by their mirror images;
               the CLUB_LASER_* anchors; each lens's span from Rig.Aims' Booth,
               Sheet and Stack windows) and no laser projectors, so the room's
               laser rows draw nothing and its flash plan takes the engine's
               onsets. The stacks leave ClubRig's sweep (ClubRigLasers) and the
               rave's laser looks (RigCache keeps no laser), brief 55 item 12.
               RigClub draws them through EclipseLasers: StadiumLasers' frame
               over the room's LaserHost, each emitter's beams on the model
               under the rig named its id (LaserFan.bind: BuildNames.Rig.Lens,
               Origin and the targets StadiumRigNames.TargetPrefix 1..N), with
               the session frame's room gate and accent, or with no frame
               (ClubRig not answering) on the music with no flash; dark with no
               music and under the Off cue, a lease or not, as ClubRig darkens
               today's lasers. The staff's controls are today's:
               the STAFF LASERS press and LIGHTS LASER SWEEP play as the
               stadium's (StadiumLightsCues on ClubLife, LaserForce snapping
               each in on the next downbeat), and the rig's Hold cue holds
               every laser where it stands. Every laser casts before any beam
               shows; a beam stops at its first hit and stays lit there: the
               halo's heads, floods, cables and line arrays, a wall, the glass,
               the ceiling, an NPC (brief 55 item 13). Rays pass through the
               lasers and every player's character (EclipseLaserStops). Only a
               drawn beam that dips under the crowd clearance (Rig.Clearance
               .OverFloor 12 over the club's floor, LaserHeadroom.dips) darkens
               that laser and its mirror partner until the next shape
               (LaserLatch, brief 55 item 8). The looks and colours are the
               stadium's rule (RigStadiumSetup.values and paletteOf over the
               venue, VenueColours.laser). The venue's Show.Families.Lasers off,
               or a room with no LaserHost, keeps them dark, warned.
Haze           36 emitter cells over the floor annulus, thin always and
               thicker with the set's energy (StadiumHaze, StadiumHazePlan),
               swelling to its thickest over a build's last bar and easing back
               over Kit.HazeSwell.EaseBars bars after the drop (HazeSwell, on the
               section map; ECLIPSE's room haze takes the swell as its burst). The
               8 cabinets' Outlet emitters run with the show (StadiumFixtures):
               a machine's Rave.Haze.Burst puffs over a puff's life at full,
               times the frame's energy, at Base of that under reduce motion,
               in white toned toward the frame's accent; off with no music. Nothing
               replicates per frame; the client folders are
               StadiumRigNames.ConesFolder and StadiumHaze.Names.
Blasts         CO2 jets, fog and confetti, particles on each client only
               (StadiumBlasts over StadiumBlastsPlan and ClubBlasts.new; brief 46
               item 37; values Kit.ShowVenues.hanmadang.Blasts over ECLIPSE's). Jets
               and fog stand on the stage parapet at the 10 Reveal stations and on
               the 8 Haze cabinets at the pylons' feet; confetti falls from wedges
               under the 3 big rings. The jets are slim, separate white columns
               (their own Size, Brightness and LightInfluence; the Rate is ECLIPSE's). They fire on ECLIPSE's event rows through
               RoomBlasts and on HanmadangLife's cue map peaks as ECLIPSE's do
               (BlastsPeakStep), the confetti on the stadium's own event
               (Event_hanmadang); the show's puffs blow the fog, at Fog.PuffShare of
               Rave.Haze's Burst and PeakBurst and Rave.Haze's Emission. STAFF's CONFETTI
               and FOG BLAST pressed in the stadium stamp HanmadangLife, as every LIGHTS kind does;
               the FOG BLAST's stream keeps the venue Haze's Emission.
Values         Plan studs from the archive through s1's ctx (answer 39's
               transform); finishes Kit.Palette keys and
               K:SeoulTowers.TowerWhite only.

33.4 TOWERS (s4)
----------------
바늘 NEEDLE (A), 바람 GUST (B) and 하늘문 SKY GATE (C), iteration 2: the
archive's bearings and heights in the reference image's shapes
(docs/detail-notes/seoul/towers-v2-reference.png; brief 42 answers 69 to
113). Iteration 1, the archive's lofts, is on seoul.
Status         Trial 3 (s4-v2t3: shells, lit lines, crowns, the pad swap) is
               the place candidate; the joint lobby and foot ring (s4-lobby)
               and NEEDLE's and GUST's sky floors (s4-sky) integrate on
               s4-v2int.
In progress    On s4 branches: answer 112's slide, the terraces, SKY GATE's
               pod and the steel collar plates.
Towers         Each about twice the archive's width (WIDTH_SCALE), with the
               archive's height:
                 Needle   A, 1,000 m. Near-round, 24 sides, a bullet taper
                          (foot x (1 - 0.55 (z / 800 m)^1.6)) to the 800 m
                          sky floor, then a glass point of 5 stepped tiers
                          (each 0.8 the one below) and the mast.
                 Gust     B, 900 m. A chamfered box 1.3 times longer than
                          wide (chamfers 15% of the half side) on the
                          archive's taper, turning a quarter turn
                          anticlockwise seen from above round a straight
                          core; a flat top stepped side by side, the outer
                          half (away from NEEDLE) about 3% of the height
                          taller.
                 SkyGate  C, 800 m. A curved slab, 306 studs at the foot,
                          about 190 at the waist (two thirds up) and the
                          crown, its stadium face hollowed like a sail; an
                          open frame crown, its opening from 700 m to a beam
                          at about 785 m under a roof slanting to 800 m, a
                          planted ledge at each mouth.
Placement      Each tower stands on its pad's archive bearing, moved in until
               its base meets the drum's outer wall: NEEDLE behind the
               stadium on the axis, GUST north of the axis and SKY GATE south
               (answer 109's swap: seoul_towers_loft.PADS stands GUST on
               tower C's bearing and SKY GATE on B's). Answer 112: both slide
               about 8 studs (at least 7.7) round the drum away from the
               boulevard, still mirror images and against the drum, so
               Hanmadang-gil's T fits between the Bamboo Prism and SKY GATE;
               the front gap between them widens slightly.
               seoul_towers_loft.design_centre places each tower; the
               footprints and joints derive from it.
Joint          A shared lobby with the concourse: an opening through the
               drum's wall on the tower's bearing, from exit to exit (the two
               stadium exits beside each tower open into its lobby). The
               rig's two megacolumns rise through the lobby, framing the way
               in; its trusses leave the drum-side face at about 120 studs.
               Answer 113: the lit end runs framing the opening start where
               the foot ring's glass meets the opening's end line; s2's foot
               band (plinth, glow, lip) stops short of them; on NEEDLE and
               SKY GATE the clerestory starts where the ring glass ends; the
               concourse slab is cut inside the opening (the plan core's
               owner), so the lobby's floor is the only floor there.
Lobby          Model Lobby in each tower's Persistent model: the stone floor
               at s2's slab from the foot ring to s2's seam, the oak ceiling,
               the ring's glass, the neck under s2's opening head with its
               glass end walls and the clerestory, the core and its
               LiftLobby (the Lobby lift row, L), the bilingual name, the
               reception desk, floating seating groups, trees and the
               stadium sign's pylon; the street entrance and its canopy on
               the side away from the drum. Arrivals reserves s5's podium
               stair and service lift (answer 100, a slot through the raft).
Foot ring      Round each base up to the terrace's floor (TERRACE_Z, 40), in
               the stadium wall's construction (brief 56 items 8 and 49 to
               60; seoul_towers_ring): piers at the drum's 26-stud rhythm
               along the ring's outer face, 3 by 7.5 studs (the drum's pier
               at the tower edge's scale), marching out from two door piers
               clear of the street entrance's canopy, each on bronze shoes
               with brass bolt caps outside and inside the ring's glass.
               Outside the glass a pier is fluted Charcoal up to the band
               (two halves either side of a groove holding a white
               RING_GROOVE line), a Charcoal block through the band, and
               above it oak halves round a bronze core showing as a
               reveal; inside, oak. Dark bronze louvres (1.2 studs thick)
               between them at the drum fins' pitch, plinth to beam,
               running on behind the band's Charcoal carrier, each with a
               white RING_LOUVRE line on its inner edge face. The broad
               white RING_BAND at the drum band's height (27 to 30 studs),
               over the piers and carriers and carried on to the drum's
               outer line at both ends, so the band runs round the stadium
               and its towers unbroken; an end that would come within SET
               of the end runs' glazing, the neck's roof or a drum pier
               stops SET short of it. A 3 by 8 stud oak ring beam (the
               roof's tower edge section), a bronze core at each pier,
               under a Stainless shingle cap flush with the terrace's
               floor, a warm Glow line under it with Kit.Light.Soffit
               lights. Over NEEDLE's and SKY GATE's joints the beam runs on
               to the drum's outer line and butts the wall's joint beam;
               GUST's stops on its end line. Models RingFrame1 and
               RingFrame2 under the tower's Lobby (at most CHUNK_CAP parts
               each): NEEDLE 36 piers, 250 louvres, 1,533 parts; GUST 42,
               283, 1,691; SKY GATE 36, 252, 1,565. The fluted Charcoal
               plinth, its warm Glow strip and the stone lip run round it.
               Its roof, at TERRACE_Z, is the terrace's floor.
               Show lines (items 59 and 63): 9 runs,
               house.stadium.<role>.001 to .003 for the roles
               tower_ring_band, tower_ring_louvre and tower_ring_groove,
               one per ring, numbered by its joint in
               dims.GALLERIES' order (NEEDLE's at GalleryA 1, SKY GATE's
               at GalleryB 2, GUST's at GalleryC 3); each a persistent
               model WallLineTowerRing<Band|Louvre|Groove><NN> under the
               tower's model, one Tower white strip a sample, clockwise
               about the tower's centre from the ring's counter-clockwise
               end (1,177 strips in all, to be confirmed).
               seoul_stadium_wall_line_runs, last of seoul_towers' MODULES,
               publishes them into SeoulPlan.Towers' WallLineDomains (kept
               out of its ArchDomains) and Show; they export with the
               stadium's runs (33.3 Show data), white only and breathing
               from dusk outside events (33.3 Show look).
Terrace        In progress (answers 96 to 107): a walkable planted horseshoe
               24 studs out that skips the drum side, behind a waist-high
               glass rail with a planter strip, closed at each end by the
               drum's glass end screen between its piers; an open stair from
               the lobby through a glass door, and the lift stop 3층 테라스
               TERRACE (storey 3, Kit.Lifts.TowerFloors.Terrace). The
               Terraces table holds its plan.
Sky floors     NEEDLE: the crown's clear-glass room at 800 m (its glass band
               reads as the lit ring), storey 200. GUST: 850 m, in a clear
               band of the facade, storey 213. Each has a bar of 6 to 8
               stools, sofa groups off the glass, telescopes with plates
               naming the towers they look at, and benches; every sitting
               place is a Seat. The stop reads <storey>층 전망대 SKY DECK
               (Kit.Lifts.TowerFloors.SkyFloor). SKY GATE's sky stop is the
               park's and reads <storey>층 하늘정원 SKY GARDEN, as its legs'
               park stops do (Kit.Lifts.TowerFloors.SkyGarden, its row's
               role; Kit.SkyGarden.Name).
Show runs      17 runs. Each is one model under its tower's model, named by
               its run id house.<Tower>.<role>.NNN, tagged ShowFixture
               (VenueNames.Tag.Fixture) with ShowVenue hanmadang and ShowRun
               its id; each part is a flat Tower white band
               (K:SeoulTowers.TowerWhite) carrying ShowDomain and ShowSample.
               SeoulPlan.Towers.Show ({Venue, Runs}) lists them and
               ArchDomains holds their domains (radius 1). Steadily lit until
               the stadium's show drives them.
                 Needle   ribbon.001-004: two bands winding each way, a node
                          plate at each crossing, the V at the sky deck
                 Gust     corner_line.001-004 on the twisting chamfers;
                          diagonal_line.001-004, one per face, winding with
                          the twist; outline.001 (ring) round the stepped top
                 SkyGate  frame_edge.001 and .002 (rings) round the
                          boulevard and stadium mouths; curve_line.001 (the
                          post's line), .002 (the far face's foot)
               The stadium wall's 37 runs (its 6 fork runs and 31 wall
               lines, 33.2 Show runs) and the foot rings' 9 lines (Foot
               ring) follow the same pattern, white only, with their
               domains exported after the rig's (33.3 Show data).
Steady         Outside the show: the foot ring's warm Glow strip and its
               ring beam's Glow line, SKY GATE's
               warm P:Glow ribs under the frame's beam, NEEDLE's MastGlow tip
               (the house mast lamp, kept on by CityLights) and the lit
               floors, about a quarter, switched by CityLights.
Contracts      seoul_towers.footprints(ctx, sources) and reach(ctx, sources),
               for s1: each tower's concave footprint (base, raft, foot ring)
               cut along the drum's outer line, and its reach.
               seoul_towers_joint.joint(ctx, name), for s2 and s3: key, name,
               centre, face, opening (halfDeg, edges, width), seam, crescent,
               gaps, ring (outline, topZ), terrace (z, ends), arch_spring.
               s3's seoul_show_runs.TOWER_RUNS: every tower run by role,
               topology and count.
Files          studio/context: seoul_towers.py (the section, footprints,
               reach, merge_module) with seoul_towers_values, _loft (shapes,
               DESIGN_SPECS, SOURCE, PADS, design_centre), _drum_line,
               _joint, _frame, _frame_levels, _facade, _lines (the Runs API),
               _crown, _crown_band, _crown_gate, _crown_checks, _lift, _lobby,
               _lobby_checks, _sky, _sky_view, _sky_checks, _gallery, _heads,
               _rows and _layout (.py); the v2 lobby's
               seoul_towers_lobby_design, _plan and _checks, and its foot
               ring's seoul_towers_ring and _ring_plan (.py). Generated:
               SeoulPlanTowers, by the Rust towers tool (pages
               SeoulPlanTowers1 to 26, one per fixed element group in
               tools/rs/seoul-facades/src/page/groups.rs; each page numbers
               its own rows and Strings, and the section module's join
               rebases them, so a change rewrites only its own page).
               Constructors:
               SeoulTowers.luau (reads SeoulPlan.Towers, marks the runs
               through SeoulShow) and SeoulTowersFacade.luau (the facade rows
               from the compact Facade table). Tests:
               studio/context/tests/seoul_towers_*.
Values         Finishes Kit.Palette, Context.Finish and Kit.SeoulTowers.Finish
               (TowerWhite, LiftDoor). Storeys by answer 67's 4 m rule.
Locks          Structural, locked: shells, slabs, glass, guards, frames,
               crowns, lit run members. Unlocked: lift leaves, furniture,
               telescopes, plates, lights (DECISIONS, brief 42).

33.6 ROOF (b1)
--------------
The stadium roof: a three-lobed timber shell over the stage, springing from
the three towers, generated offline into SeoulPlan.Roof (plan key Roof, run
last). Brief 42's answers:
  119  a three-lobed shell, three arched mouths, one over the arrival
       between GUST and SKY GATE
  120  closed over the stage; the roof carries the rig's rings
  121  pale oak ribs in a crossing lattice, dark bronze nodes with brass
       bolt caps and through-tenon ends
  122  a pale metal shingle skin, seams over the ribs (finish: 138)
  123  the three rig trusses become the three oak-clad bronze spines
  124  the design shell: S 180 at each mouth's crown, 220 over the stage
       (lowered by brief 43's answer 7, Heights below)
  125  each mouth's deep oak edge beam with a steady warm light line
  126  steady warm uplights on the oak underside, lit from dusk (the sky's
       DayNight, as the terrace bollards); the show plays on it
  127  bronze shoes at each tower and a lit glass slot (b3, b4)
  128  raised tiles scattered evenly
  129  dry under the roof (the rain hook below)
  130  full detail (budget with 145)
  131  the speaker arrays stay where they are
  137  NEEDLE's and GUST's collecting beams 001 and 003 go (s3)
  138  shingles and raised tiles in Palette Stainless
  139  the spines rise with the shell; the rings hang on long hangers
  140  the stadium's fixtures reach the roof (s3, per venue)
  141  no look round; one delivery with the roof
  142  (superseded by brief 43's answer 10)
Brief 43's answers:
    7  halve it all along: every point of the edge's underside rises
       over the drum's top by half its design rise; the centre drops
       with the mouths' crowns
    8  the rings stay at their heights; only their hangers shorten
   10  SKY GATE's spine lands in a bronze shoe on the tower's face, as
       at NEEDLE and GUST; beam 002 stays above as an exposed feature
   11  at NEEDLE and SKY GATE the edge runs straight past each recess
       pocket along the face's slot line, the columns behind it
   12  columns 001 to 004 and beam 002 stand proud of the edge, their
       gap kept
  145  full detail with the oak deck boards, 40,000 to 52,000 parts
Files          studio/context/: seoul_roof.py (the facade: section, checks,
               client and the published functions), seoul_roof_geom.py (the
               pure shell: surface S, outline, the return's landing),
               seoul_roof_slot.py (the tower edges' chains),
               seoul_roof_window.py (the outline window at the return's
               corners), seoul_roof_lattice.py (the lobes, pencils, ribs,
               courses, crossings), seoul_roof_pieces.py (convex pieces,
               boxes, rectangles), seoul_roof_dims.py (every shared value),
               seoul_roof_fit.py (the contract's fit checks and
               seat_boxes), seoul_roof_envelopes.py (roof_envelopes'
               boxes), and the modules in build order (seoul_roof.MODULES):
               seoul_roof_spines, seoul_roof_edges (with
               seoul_roof_edges_checks, seoul_roof_edge_slides, the pure
               uplight slides, and seoul_roof_edges_return, the arrival
               mouth and its return), seoul_roof_ribs (with
               seoul_roof_ribs_layout, the pure lattice), seoul_roof_skin
               (with seoul_roof_skin_checks) and seoul_roof_checks (the
               whole-section checks, with seoul_roof_fork_rules; writes
               nothing). Generated:
               SeoulPlanRoof (paged, SeoulPlanRoof1..n) and
               SeoulShowPlan.Roof. Tests: studio/context/tests/
               seoul_roof_test.py and seoul_roof_<geom, spines, edges, ribs,
               skin, checks>_test.py (run_suites --only seoul_roof).
Published      seoul_roof.roof_springs(ctx): nine springs {tower, role,
               point, dir, section}, per tower in the shell's order (Needle,
               Gust, SkyGate) spine, edge_l, edge_r; b3's and b4's shoe ids
               follow that order. A spine's point is on the tower's face
               (every tower's, answer 10); an edge's point is its
               beam's end face centre less SLOT_W along dir
               (seoul_roof_edges.end_frames), so the end face is point +
               SLOT_W dir; SKY GATE's edge_r is the return's root, which
               lands on the portal column (answer 142): dir square to the
               column's arrival face, the point SHOE_DEPTH out from it at
               the return's end plate's middle, section the skew cut's width
               by 12. roof_edge(ctx, tower): the oak edge's line SLOT_W
               off the tower, at the deck line. roof_envelopes(ctx): the
               roof's boxes (spine, mouth and return, tower edge runs and
               shell tiles, rig_envelopes' shape). roof_return(ctx): the
               return {tower, points E and J at its top, section}. spine_curves(ctx): each spine's
               centre curve, spring and section (s3 hangs the rings from
               them). dry_zone(ctx) and client: SeoulShowPlan.Roof.DryZone
               {Polygons, ZMin, ZMax}. The section's tables carry Lowest and
               ModuleRows (each module's first and last Parts row).
Parts          by module (each module's own run): spines 3,786, edges 813,
               ribs about 17,070, skin about 24,040: about 45,700 before the
               deck boards (answer 145's 40,000 to 52,000).
Heights        dims.EDGE_RISE_SHARE (answer 7) lowers the design shell
               (dims.DESIGN_CROWN_Z, DESIGN_CENTRE_Z, the springs at the
               trusses' centre) in seoul_roof.heights and spring_z: each
               edge's underside rises over the drum's top (z 67) by half
               its design rise. S 169.5 over the stage and 129.5 at each
               mouth's crown (the edge beam's underside 117.5). Deck lines
               at the towers 105.43, spine springs at z 97.24, edge springs
               at 99.43 (the edge beam's underside 93.43), all three towers.
               The lowest underside (the dry zone's top and the section's
               Lowest) is z 89.06. dims.OPEN_BAND_MIN scales with the edge
               (20). Members: spines 4.03 by
               16.37, mouth edge beams 4 by 12, tower edges 3 by 8, ribs 1.6
               by 3.2; the skin to S + 1.3.
Towers (b4)    The roof reads the towers' outlines from b4's seat module
               (seoul_towers_roof_seat.face_band: the outline stepped in at
               the facade's recesses, its facets and the exposed rig
               members' faces; SLOT_W; shoes(ctx)), the design lofts
               (seoul_towers_loft.loft) and then a stand-in as PROVISIONAL
               fallbacks. The shoes read roof_springs; the slot runs along
               roof_edge. The tower edges are SLOT_W off every outline
               through the roof's band (sampled either side of each recess
               step, each recess pocket bridged straight across its mouth,
               answer 11) and dims.BEAM_GAP off each exposed member standing
               in it, chords included.
Wall (w1)      Brief 56 item 41: each mouth edge beam's light line runs
               unbroken through a slot in each of the stadium wall's top
               shoes (where a pier bearing's radial meets the beam's axis);
               an uplight housing a shoe would overlap slides along the beam
               clear of the shoe's reach (the wall's SHOE_REACH_ALONG, or
               SHOE_END_REACH_ALONG at a beam's ends) plus the line's
               reveal (seoul_roof_edge_slides). Items 21 and 40: the
               checks leave the wall's fork family out of the 20-stud open
               band: its top shoes may touch the mouth edge beam (at most
               JOINT_TOL into it) and keep the line's reveal off its trim,
               no other fork row touches a mouth's rows, and the family
               keeps its measured clearances from the ribs and the tower
               edges; every other Stadium row keeps OPEN_BAND_MIN
               (seoul_roof_fork_rules).
Rig (s3)       The roof reads the trusses and beam 002 from the archive
               (never s3's rig functions, which read roof_springs and
               spine_curves); the spines replace the trusses and the rings
               hang from spine_curves. The checks read s3's rig_envelopes:
               an exposed member (its Exposed field) keeps dims.BEAM_GAP
               from the roof, every other member dims.FIXTURE_CLEAR.
Arrival        Brief 59 item 4 (the user): the arrival mouth (GUST to SKY
               GATE) is mirrored about the entry axis, and at its end E its
               edge beam runs on into a level return, RoofReturnSkyGate, in
               its section (4 by 12, its top on SKY GATE's deck line) to J
               on SKY GATE's portal column 003. It lands on the column's
               arrival face (the side on the corner toward E,
               seoul_roof_geom.landing), its end cut parallel to that face,
               the seat's SHOE_DEPTH (3.3) off it. Its shoe seats wholly on
               the face: the cut's middle (the spring) stands half the cut's
               width (5.04 at the skew) and the seat's SHOE_MARGIN (1.0) in
               from the face's outer end, J the cut's end beyond it, and the
               return aims from E at J (Shell._seated): r 276.83, archive
               317.57, the return 26.51 long and 37.5 degrees skew to the
               face. The end's bronze plate lies along the cut and an oak
               fill closes the triangle to the length's square end. The beam
               turns at E in plan on a level station (a bronze core in the
               reveal): the mouth's side stops in a level end square to its
               last chord, and its last oak length rises from that end's top
               edge on a springer (answer 127's two bronze wedges, no
               plate), so the return stays level. The mouth has no station
               next to E: its last length runs from the station before to
               the springer (12.6 long at 27 degrees). The warm line runs on
               unbroken under the springer, LINE_REVEAL clear of the wedges,
               and on under the return, a Soffit light and an uplight on it;
               the return's envelopes hold the beam and its line as separate
               bands. The plate is SKY GATE's edge_r spring, its shoe's back
               on the column; SKY GATE's tower edge starts at J and dies
               into the return's inner face. The outline window eases off
               E's corner (it points at the stage) over the return's first
               half, so S has no crease along E's ray. J's corner is a beak
               (the return rising to J, the tower edge falling back from
               it), so from the return's middle as far again past J the
               window reads a bridge across it, blended in over the outline
               band so it still closes on the outline: S's crease along J's
               ray is 0.83 four studs in and 0.13 at most from eight in. The
               strip between the
               return and SKY GATE is open sky; the wall's forks land on the
               mouths only.
Rain           The sky mask covers the roof as built, so no rain falls under
               it and the weather sounds give muffled thunder and dry steps
               there (section 13, Sky mask). studio/sky's BowlRoof reads
               SeoulShowPlan.Roof.DryZone for the bowl's interior zone
               (BowlZone, through DryZoneLive) and DryZone is BowlRoof under
               the name the club's beam limit reads.

34. THE STORE (brief 61)
------------------------
Brief 61 items 25 to 33, 42, 50 and 51 (docs/prompts/61-monetization.md).
What MOONLIGHT sells for Robux. Every value is Kit.Store (script-only: no Build or
context constructor reads it); the user's words for each product are its Name,
Line and Description. MOON stays earnable: Robux only gets a player there faster
or buys extras (answer 1).
Store core    ServerScriptService.DalbitProfile.Store is the one owner of
              MarketplaceService: it alone sets ProcessReceipt and listens to the
              purchase-finished events (StorePasses: pass ownership; StorePolicy:
              PolicyService; StoreSaves: the direct write for a player who is not
              here; StoreTypes: the ports). The rules are pure,
              ReplicatedStorage.DalbitProfile.StoreRules. Every call to Roblox or
              the DataStore is in pcall with Kit.Store.Retry.
Receipts      A receipt is granted by one write that also records its PurchaseId
              in the profile's `receipts`, and PurchaseGranted is returned only
              after that write landed. Any failure, an unknown product, a product
              with no Id or a profile that can't be read returns NotProcessedYet
              and Roblox delivers it again. A receipt already recorded returns
              PurchaseGranted without granting twice. A buyer or recipient with a
              live profile gets the entry in the session ledger and a forced save;
              anyone else is written to their key directly. A paid purchase is
              never refused after the charge: every check (canPrompt) runs before
              the prompt.
Gift intents  Roblox can't gift game passes, so what can be bought for someone
              else (premium items, MOON packs) is a developer product. Before the
              prompt the buyer's profile saves the intent (recipient and giver by
              product id, `pendingGifts`); the receipt sends the grant to the
              recipient's saved profile even if they have left, then records the
              buyer's receipt and clears the intent. One intent per product: a
              second prompt replaces the first. With no intent the buyer gets it.
              A gift whose recipient got the item meanwhile goes to the buyer; if
              both own it the buyer gets MOON at Kit.Store.MoonRate's pack rate.
              Buying premium items for someone needs the GIFT PASS (or STAFF).
PolicyService GIFT for premium items and for Gift MOON hides when the buyer's or the
              recipient's IsPaidItemTradingAllowed is false, and
              IsEligibleToPurchaseCommerceProduct is checked before any prompt
              (Kit.Store.PolicyKeys; StorePolicy.mayGift, mayBuy). The MOON
              cosmetic gift follows canGiftMoon (section 30). No paid
              random items exist.
Passes        Kit.Store.Passes (PassOrder): VIP 499, DOUBLE MOON 299, GIFT PASS
              99, PHOTO EXTRAS 149, BARTENDER PASS 149, CHEF PASS 199, DJ PASS 299.
              Ownership is checked at join and again when a pass purchase
              finishes (a finished purchase marks the pass held without asking
              Roblox again); held passes save in the profile (`passes`). The
              profile server publishes each as the Player attribute
              Kit.Store.PassAttributePrefix .. key (Pass_Vip, Pass_PhotoExtras
              and so on, true or false). STAFF use every pass and get no
              multiplier.
Products      Kit.Store.Packs: 500 MOON for 99, 1,650 for 249, 6,250 for 699 Robux
              (the same three for Gift MOON, sent to a player here with the GIFT
              FROM toast). Kit.Store.Moments: DRONE SHOW 99 and CONFETTI 25.
              Kit.Store.Items: the premium items by Catalogue id (below). Every
              Id is nil until the user creates the passes and products
              (USER_REQUIRED_ACTIONS.md) and the ids come back to Kit.Store; an
              entry with no Id shows dimmed and unavailable, never an error.
MOON          Kit.Store.Multiplier: VIP 1.5x, DOUBLE MOON 2x, both 3x
multipliers  (ProfileMultiplier; STAFF none), each grant rounded to the nearest
              whole, halves up (5 at 1.5x is 8). They multiply MOON earned by
              play (meals, toasts, jobs, shifts, visits, DAILY, celebrity visits,
              UMBRA, TEAM; ProfileKinds.Multiplied) and are applied when a grant
              is credited, so the ledger and the toast carry the final points.
              Never multiplied: packs, gifts, refunds, the welcome, rank-ups
              and the other fixed grants (goal rewards, FIRST NIGHT, set rewards,
              NIGHTS OUT milestones).
VIP set       Catalogue items with Sale.Vip, held while the VIP pass is held and
              never sold: the title_vip title (gold under the name; owners who
              bought it with MOON keep it), GOLD MOON CHOPSTICKS, GOLD MOON CUP,
              VIP CRESCENT PIN and MIDNIGHT VELVET SCARF. A Catalogue item has
              exactly one of price (MOON), earn (an earned title) or sale
              (Catalogue.Sale.Robux or Sale.Vip), so the boutique and the vitrine
              (items with a price) leave the Robux and VIP items out, or none
              when ownerOnly: the five TONGS made CHOPSTICKS (COPPER, MOONSTONE,
              TITANIUM, GILT, JADE; brief 74 item 36), kept by their owners and
              no longer sold, shown in the boutique's TONGS case (their `case`)
              only. A stored profile's tongs ids and TONGS equip moved to them
              once (Kit.Profile.Version 2, ProfileUpgrades).
Premium items Catalogue items with Sale.Robux, each its own developer product:
              OBSIDIAN CHOPSTICKS 49; GOLD-LEAF GRILL PLATE,
              STARLIGHT SHADES and NEON FAN 79; AURORA SCARF and LANTERN UMBRELLA
              99; HOLO LIGHTSTICK 149; MOON HALO 199. Their worn effects
              (ProfileFxRules, ProfileFxClient; values Kit.Profile.Effects, the
              Catalogue's fx and fxTo fields): the UNBROKEN and HOLO lightsticks
              pulse on the beat in ECLIPSE (read from the club rig's Beat
              attribute, only for parts inside ECLIPSE) and in the entrance hall
              (HallPulse's HallPulse attribute on the HallLights Folder under the
              LocalPlayer, for parts inside the hall lights' gate), the
              aurora scarf's colour drifts, the moon halo breathes; REDUCE MOTION
              holds them at rest. The three animations SKY STEP, FLOAT and FIREWORK CHEERS are
              built in studio/anim/out/premium (the user uploads them) and stay
              out of the catalogue and the lists until their ids arrive.
Moments       SkyMoments (studio/sky) starts a drone show, ClubMoments
              (studio/club) fires the confetti cue only for a buyer in ECLIPSE.
              DalbitProfile's Moments runs the queue (MomentQueue, MomentRules,
              MomentsRuntime finds the two modules by Kit.Store.MomentModules):
              one at a time per server, up to Kit.Store.MomentQueueMax (5)
              waiting, shown as NEXT in the STORE tab and FULL beyond that (the
              check is before the prompt; a paid receipt can pass it). A toast
              for everyone ("<NAME> STARTED A DRONE SHOW"). A paid moment is
              saved as owed (`owedMoments`) until it runs and re-queues on the
              buyer's next join. VIP's free daily confetti: the FreeMoment
              action, once per UTC day (`lastFreeMoment`), in ECLIPSE only. The
              champagne tower is not a moment (it is a free ECLIPSE menu item).
VIP booths    studio/npc VipBooths (pure rules in client/VipBooth): the seats of
              each chunk named VipBooth_* are held as one claim while a VIP
              holder (Pass_Vip) is inside Kit.clubBox() and nobody sits in the
              booth, with the seat attribute VipHeld; NPC parties skip a held
              booth. A reserved seat still checks entitlement before
              admitting a walk-on player. The mobile prompt reads
              RESERVED through VipBoothClient. The claim ends on
              any sit, foreign claim or when no VIP holder is in the club.
Photo extras  Section 28's Extras row (PHOTO EXTRAS pass); BuyRobux (Pass,
              PhotoExtras) from its dimmed chips.
Meshes        Cosmetics are built from parts until an item's meshes are
              uploaded. CatalogueMeshes (generated by tools/meshes/
              gen_catalogue_meshes.py from tools/meshes/ids.json, never
              hand-edited) lists each item's mesh and map asset ids. A script
              can't create a mesh or set a SurfaceAppearance's maps from an id
              at run time, so the templates are built in Edit:
              ServerStorage.DalbitBuild.Build.CosmeticMeshes (run on its own
              from execute_luau, outside Build.building) builds
              ReplicatedStorage.DalbitCosmeticMeshes (ProfileMeshNames.Folder),
              one Folder per complete item holding one MeshPart per mesh by
              name, each with maps carrying its SurfaceAppearance, each folder
              stamped with its entry's Fingerprint (CosmeticMeshPlan, pure);
              a rerun rebuilds only changed items and removes gone or
              incomplete ones, and a failed item is left out and listed.
              ProfileMeshes clones an item's MeshParts into its template (pure
              parts ProfileMeshRules and ProfileMeshCache) and ProfileParts
              clones it for the worn item, the table flair, the shop's preview
              and the boutique and vitrine displays. An item with no entry,
              with ids not all set, or with no template folder or a mesh
              missing from it shows its parts version (one warning per item for
              the last two). The first get of an item clones its template
              inline, so an item shows its meshes the first time it is worn or
              shown. The constructor ran in TestPlace3 (44 items, 75 meshes, 57
              SurfaceAppearances) and the Play there showed the meshes.
Table meshes  The table items (food, drinks, the setting, the tray, the tablet)
              and the held CHOPSTICKS cosmetics' finishes are built the same
              way. FoodMeshes (generated by tablemeshes gen from
              tools/meshes/table_ids.json, never hand-edited) lists each item's
              stages and meshes and each finish's meshes;
              ServerStorage.DalbitBuild.Build.FoodMeshTemplates (run on its own
              from execute_luau at a MOONLIGHT turn) builds
              ReplicatedStorage.DalbitFoodMeshes (FoodMeshNames.Folder), one
              Folder per template key (FoodMeshKeys: one per upload spec)
              holding one MeshPart. At run time
              ReplicatedStorage.DalbitFood.FoodMeshModels is the switch, on the
              server and every client: a recipe builds its parts version, then
              dress swaps it for every stage's meshes (keeping the item's keep
              list: the tablet's Screen, the tray's Board, the stew's steam
              handle) and restage shows the stage the entry's Level, DishLeft,
              Fill, Pieces, bites or simmering pot select by Transparency alone,
              handing Liquid, RelCF and FullH to the shown stage so setFill
              works unchanged. Tinted meat takes FoodTone's colour on its
              SurfaceAppearance (FoodMeshModels.paint). A meshed item is built
              full at every distance. Held copies show their bite stage at their
              built size. An item with no template shows its parts version all
              session (one warning per item); there is no late swap.
              Kit.Food.Mesh names the attributes and the slab, tray and tablet
              pseudo-recipes. The house CHOPSTICKS and SCISSORS and the
              Build/Props empty setting stay parts for now
              (docs/detail-notes/72/runtime-switch.md section 4).
ProfileApi    ServerScriptService.DalbitProfile.ProfileApi is the profile's
              owner API for other server systems (the goals, the titles). Signals
              granted, loaded, stat, purchased and fed (a verified delivery
              for FEED A PLAYER). Grants include grantFixed (never
              multiplied, each id once), grantPlay (multiplied) and grantTitle
              (an earned title); the saved sections section and setSection;
              read; bump(player, stat, delta) adds to a counted stat with no MOON
              (MIX's greatSets, HEADLINER at 10). Grant kinds are
              ProfileApi.Kind. Enter, Order and Rank fire. TEAM grants
              arrive as Play. Offline tests: ReplicatedStorage/DalbitProfile/tests/store*.luau,
              profile_earn, profile_api, moments, mesh_*, fx and the rest of
              DalbitProfile's tests.
Open          Nothing here has run in a place: the purchases, gifts, moments,
              booths, photo rows, worn effects and meshes wait for the Play run
              (the item 37 list in docs/builders/mb1.md).


35. PLAYER SHIFTS (brief 61; 6c design items 1-16)
-------------------------------------------------
Brief 61 items 34, 35, 43, 44, 49 and 58 (docs/detail-notes/6c-design.md items 1 to 16).
Any player can work a role: a shift is clocked in at a time clock and runs the
role's jobs against the NPC job queue, paid in MOON. ReplicatedStorage.DalbitWork
(pure: WorkConfig, WorkNames, WorkRules, JobRules, DeckRules, FrontConfig,
FrontRules, TeamRules, WorkLocks, WorkPiping, WorkArgs and WorkViewRules) and
ServerScriptService.DalbitWork (Work.server, thin wiring over WorkShifts, Jobs,
Decks, the front jobs, WorkTeam, WorkClocks and the rest). The values are
DalbitWork's own WorkConfig (not Kit); offline tests in each folder's tests/.
Time clocks   One brass punch clock per floor, built at run time under
              Workspace by WorkClocks from WorkRules.clocks' places: the main
              floor on the core's west face south of the main service door, the
              lower floor on the core's north face west of its door, each with
              one ProximityPrompt (the HUD shows the clock-out words on its own
              copy while the player is on shift). A press opens the WORK panel
              or clocks the player out. Shift times are the server clock.
              A new shift waits for the profile to accept earnings. WORK
              refreshes when ready, even if the first read failed. Players
              leaving can finish a shift but cannot start another.
WORK panel    WorkHud, BarHud, HostHud and DecksHud (studio/player/client)
              with WorkState, WorkUi, WorkPills, WorkPrompts, WorkCard: the
              chips by group (Kitchen, Floor, Bars, Club, Front), each OPEN,
              FULL or LOCKED (a lock's row: UNLOCK with its MOON price, which
              asks UNLOCK THE <ROLE> ROLE? with PRICE, CONFIRM and CANCEL;
              short of the price a BALANCE row and NEED n MORE; the pass chip
              its pass's name and Robux price, hidden while the profile says
              canBuy is false; the hall line chip reads BACK IN mm:ss while a
              skip's bar runs), the ON SHIFT pill (one row: the role, its rank word
              and CLOCK OUT) with the role's work goal in a pill of its own
              under the top-centre controls (a message: it moves no control;
              brief 61 item 155), the job prompts at stations. The top-centre
              pills and the DJ line's left cards hide while the hall DJ panel
              is open (TopStackRules.hidden). The client builds
              WorkConfig locally and talks to the server through one State
              remote and one Request remote (WorkRemotes; WorkArgs checks every
              argument, DalbitShared.Limiter rate-limits).
Roles         Kitchen: COOK, PASS. Floor: SERVER, LOWER SERVER, RUNNER. Bars:
              GLASS BAR, UMBRA BAR, CART. Club: ECLIPSE BAR, HALL DJ (the DJ line).
              Front: HOST, VIP HOST, SECURITY, COAT CHECK. Clocking in takes the
              chip's NPC off the floor (StaffBus.clockIn through LifeClock; the
              house retires one and may refuse) and dresses the player in the
              role's uniform. Clocking out, or leaving, sends the NPC back.
Front roles   COAT CHECK: a coat rail built at run time from Plan.COAT_CHECK; TAKE
              COAT and RETURN COAT for guests. SECURITY: WAVE IN at the podium
              (a guest waits at most FrontConfig.AutoSeconds, then walks on),
              HOLD BACK (Celeb.holdBack steps a visit's fans back once per
              visit). VIP HOST: WELCOME on the ledge (once per guest), SEAT VIP
              (HostDesk.seatVip walks a VIP-pass request to a free VIP booth;
              nothing is moved) and POUR TOWER (Tower.stack and pour for a VIP
              booth's champagne tower; with a VIP host on shift the tower waits
              up to AutoSeconds, then the house stacks it). HOST greets and
              seats through the host desk.
ECLIPSE bar   While a player tends it, every FrontConfig.BarOneIn-th club
orders         arrival (one in twenty) walks to the bar and orders a drink from
              MenuData's ECLIPSE drinks, in turn; the player's MIX serves it and
              is paid as a MIX job (FrontJobs).
Guest floor   A worked coat check, security podium or ECLIPSE bar sees a guest
              at least every FrontConfig.GuestFloorSeconds (120) even at a Low
              crowd, sent by FrontRules.floor when no natural job came in that
              time (the user's rule, item 58). The rest of the crowd is unchanged.
              With the coat rail full, the coat post's guest collects the oldest
              NPC coat and waits for RETURN COAT; none hanging, no guest.
DJ decks      The HALL DJ chip reads the DJ line from server start (brief 61
              item 148): a press in WORK joins the line through DeckHooks.line,
              never a clock-in, so the line is the only way to be hall DJ; the
              hall's claim (DeckHooks.hallClaimed), held while the players
              hold the hall, only hands the deck to the mixer. The line counts
              a player in the hall
              while their character stands in the hall's music zone, by
              MusicRooms' own rule (the louder floor, then its room zones'
              Room<i> boxes through RoomAt, else the floor's Rest, which for
              the main floor is the hall), inside the Building only (DalbitMix
              MixPresence and MixLineProbe.presence, each tick): 60 s out of it
              drops a waiting or called-up player from the line; a player on
              the decks (the DJ, a back to back guest, the incoming DJ) whose
              character stands outside their venue's area loses the decks at
              the next tick, however they left (MixLinePresence), while one
              whose character died or was removed (a respawn, MixLineAbsence)
              keeps the same grace (MixConfig.Line.OutOfHallSeconds) until
              the new character is inside the area of the venue whose line holds their role; only players in it
              vote SKIP DJ or are invited back to back. The server keeps the
              Player attribute Kit.DjLine.MusicAreaAttribute true there and nil
              elsewhere. Taking the decks stands the DJ at Plan.DJ_SPOT behind
              the console facing Plan.DJ_FRONT, and a back to back guest
              MixConfig.B2b.GuestOffsetStuds beside it on their deck's side (A
              left, B right), facing the same way (MixLineSpot.stand,
              MixLineStand; not moved while dead or riding a lift car), so the
              room sees who is DJing and the on-air stamp runs. Placing is
              DalbitLifts' LiftBodies.place: the character is freed first from
              whatever holds it (a seat or any joint to an anchored part
              outside it, a paired dance, a lift ride once the lifts register
              its hold) and stands once nothing holds it, or after
              Kit.Lifts.FreeSeconds anyway. However a DJ's seat ends (leaving
              the server, the shift ending elsewhere or idle, CLOCK OUT, the
              LEAVE THE DECKS? confirm's LEAVE (SeatEnd.Asked, the one leave
              path, ending as CLOCK OUT does), leaving the venue, a staff
              REMOVE DJ or a passed SKIP DJ vote), the line decides the turn's
              outcome, card and pay once (MixLineRules.seatEnded over the seat
              record in MixLineSeat: who is seated, where they stand, whether
              they earn), so the order the systems hear of it changes nothing;
              Work leaves a leaving player's line seat to the line. At a handover
              the outgoing DJ first steps MixConfig.Handover.RearStuds back
              from DJ_SPOT, away from DJ_FRONT, off the plinth to the booth's
              rear before the south glass (MixLineSpot.Side.Rear), and an
              outgoing guest as far back on the side of the deck not on air
              (RearLeft for A, RearRight for B), then the incoming DJ stands on
              DJ_SPOT; nobody shares
              the spot, and the outgoing DJ keeps the panel read-only
              (MixPanelAccess: their Mine.State HandingOver) until the line
              clocks them out: <NAME> HAS THE DECKS in its header, every
              control unavailable but MORE, LEAVE DECKS, the tabs and DECKS.
              A back to back host sees the guest's deck and channel strip
              unavailable (DECK B <NAME>, the meter live). LEAVE DECKS asks
              first: LEAVE THE DECKS?, LEAVE (Danger) and STAY (Primary,
              focus first, B; STAY closes the DECKS panel as well as the
              confirm). The open panel's DECKS disc and the
              console prompt (reading LEAVE THE DECKS for a player on the decks;
              MixLineHud fires MixLeaveAsk, MixPanel opens the panel if closed
              and then the confirm) ask the same; the server does nothing on
              that prompt press, and LEAVE sends the usual leave request. A
              deck holder sees one console prompt per state: OPEN DECKS (the
              panel's reopen prompt, MixPanelReopenPrompt, on the deck part
              where the venue has one) only while the DECKS panel is closed,
              and LEAVE THE DECKS only while it is open (MixReopenState: the
              panel is closed on a holder, where MixLineHud hides its prompts). The key hint row over the full panel shows
              the keyboard's caps and words, or the gamepad's (MixKeyHints,
              MixKeyRow). A handover called off (IncomingLeft,
              HandoverCancelled) puts a pair sent to the rear back on DJ_SPOT
              and the guest's deck side. When the house
              holds the decks after a turn and nobody is on them, called or
              waiting, the hall is released at the held deck's end
              (MixHallRelease): Playlists.release, and the claim is given
              back, so the house's music rules return until the next
              take claims it again; a take while that release is pending calls
              it off.
              The line's cards (MixLineHud) stand at
              the left edge under the chat window and its input bar: YOU'RE
              UP, TAKE THE DECKS with its clock (the take is the booth
              prompt, which pulses from the press until the player is the
              DJ, a new call, a refusal or the offer's end; the server
              answers every press, even one its rate limit drops; a refused
              take shows the notice DECKS BUSY, TRY AGAIN when the decks are
              busy, or CAN'T TAKE THE DECKS when the seat was refused or the
              call-up had expired; every refused line press shows its notice
              there through one table, MixLineApply's (REMOVED BY VOTE, TRY
              LATER; ALREADY IN THE LINE; NOT YOUR TURN YET; HANDOVER UNDER
              WAY; CAN'T PAIR WITH THEM NOW; INVITE EXPIRED; and LEAVE THE
              DECKS FIRST for a JOIN at one venue while on the decks at
              another), the rest silent; an invite the guest can't take tells
              the host about the guest, from the same table's about words
              (THEY'RE NOT AT THE BOOTH, THEY'RE BUSY, THEY CAN'T DJ NOW; any
              other reason about a guest is silent); a deck holder reads their notice in
              the DECKS panel header's tag, right-aligned at the Heading tier
              as the DJ LINE panel's tag is, for the same
              MixLineConfig.Notice.Seconds (the server clears the Player
              attribute MixLineNames.Mine.Notice; MixPanelHeader.lineNotice; a
              notice arriving while the panel is closed opens it,
              MixPanelHeader.opensPanel),
              taking the track title's place on a deck tab and SONG's on the
              mixer tab), and the DJ's turn-end card for 15 s from
              the turn's end (the set word and grades, or LEFT EARLY or SKIPPED;
              SHIFT and JOBS as the MOON paid with VIP or DOUBLE MOON applied,
              each a MOON amount (+[coin] N; MixLineView carries the numbers),
              MixLinePay, a row with nothing earned left out; REJOIN DJ LINE, or
              DJ LINE BACK IN while a vote's bar runs; the gamepad's B closes
              it; no card for a B2B guest who left; a B2B host who leaves the
              decks gets LEFT EARLY at once, unless they left the server; no
              hairline on a card with no pay rows). Everything else about
              the line is the DJ LINE panel's (brief 61 items 159 and 165; the
              DjLine and PhoneDjLine boards; DjLine over MixLineDiscFlow, one
              state machine, MixLinePanel.model and MixLinePanelLayout): the
              disc on the rail (section 29) in a music area off the decks,
              its ring pulsing for unseen news until the panel opens; the
              panel's header DJ LINE and its tag (the count, LINE EMPTY,
              DECKS FREE, or CALL MISSED, LEFT THE DJ LINE, UNLOCK,
              COULDN'T JOIN, DJ ROLE LOCKED), NEXT and YOUR PLACE, JOIN or
              LEAVE DJ LINE (LEAVE asks LEAVE DJ LINE?), YOU'RE UP with TAKE
              THE DECKS, BACK IN while barred, UNLOCK and DJ PASS with their
              prices (UNLOCK asks UNLOCK THE DJ ROLE? with MOON <now> TO
              <after> from ProfileState's balance, CONFIRM unavailable when
              it is short; both through the profile server as the WORK
              chip's), and under a rule the set
              block: SKIP DJ (asks START A SKIP VOTE?), SKIP DJ IN m:ss
              before voting opens, not drawn when no vote can start; the
              vote's SKIP DJ? and clock with YES and NO or the tally and
              VOTED; the result; the B2B invite. No hint or reason lines.
              Leaving the music area, however, drops the panel and unseen
              news. The hall's decks are the
              player DJ's
              mixer panel (DalbitMix: two decks with PLAY, CUE, LOAD, SYNC, hot
              cues, loops, jog and tempo, a three-band EQ, filter and fader per
              channel, the crossfader, HEADPHONE, HYPE and MORE). Each jog
              is drawn as the Main board's (brief 61 item 156; MixPanelJog
              over MixJogRules, every size Kit.Display's Jog values): its
              ring lit while the deck is on air (MixPanelAir.onAir), a
              band ticked every JogTickDegrees, the centre lines top and
              bottom, - and + on the lower halves (the held nudge's side
              lit, the band filled), the centre's deck letter (full panel
              only) over the time left or, on an empty deck, the house
              crescent, the cue notch at the cue's angle and the position
              notch turning once per JogTurnSeconds of play. A deck another
              player holds (a B2B partner's) shows the jog unavailable; on
              a pad each half is a focus stop with its own half ring, and
              A holds that half's nudge. The DJ line is the only way to DJ:
              its three venues (DalbitMix MixVenues: the hall, HANMADANG and
              ECLIPSE) seat their DJs through the HALL DJ chip, ECLIPSE's and
              HANMADANG's booked apart beside the chip's NPC DJ. At ECLIPSE the
              JOIN prompt stands on the lower floor in front of the console;
              a called DJ is moved onto the booth at B2B's Deck and back to the
              JOIN point when the seat ends (MixVenues.clubBooth), and the
              line counts a player in ECLIPSE while they stand in its music
              room (Kit.clubBox). While the line holds the club's zone
              (SoundSync Handed_Eclipse) Hina walks by the back line to her
              spot behind the free side's waiting spot and animates only,
              and the booth's rotation pauses (ClubLifeHold, ClubLifeDeck over
              ClubLifeAside.hold); the show, rig and dancers follow the deck
              on air (MixOnAir), and good blends draw the dancers' cheer on
              the Crowd bus, with no HYPE and no cheer sound. An event night
              or a guest set pauses the line (LINE PAUSED, still joinable):
              the player on the decks finishes the turn and the guest DJs wait
              at the booth's two waiting spots until Hina is back on the deck
              after the release. Decks (DalbitWork) keeps who holds the line
              chip's deck and fires HYPE: a CLEAN at the hall's decks
              (DeckHooks.hype) plays the licensed crowd cheer
              (Kit.Sound.Assets.HypeCheer, asset 9120974708) through the hall's
              zone (DecksCheer, which DecksHud runs on every client). DeckHooks
              (DalbitWork) is the one seam other systems bind (stopped when a
              DJ stops, line, remove, hype); the DJ line's mixer (DalbitMix's
              Mix.server) binds it.
Pay           Flat in every role: JOB 5 per job and SHIFT 50 once a shift has
              lasted Kit.Profile.Shift.MinMinutes (15) with MinJobs (3) jobs
              (Kit.Profile.Earn; both multiplied as play). FIRST SHIFT: the first
              shift a profile ever saves pays SHIFT after Kit.Profile.FirstShift's
              5 minutes and 3 jobs. ProfileRoles pays from the shift event
              ServerStorage.DalbitWork.Shift (ClockIn, Job, ClockOut).
Ranks         Per roster role, by shifts saved in that role (Kit.Profile.Ranks):
              NEW, CREW (5), SENIOR (15), LEAD (30). Each rank-up grants 25 MOON
              once ever (grantFixed, never multiplied); the ON SHIFT pill shows
              the rank word, and SENIOR and LEAD put brass then gold piping on
              the uniform (WorkPiping). LEAD earns the role's title.
TEAM          +5 MOON (Kit.Profile.Team, played so multiplied, toast TEAM) to
              each player in a dish's chain (cook, pass, carrier, diner) of at
              least two players, at most once a minute each (TeamRules, WorkTeam);
              a player cook's dish for a player diner carries the cook's name
              card "FROM THE KITCHEN". Chains of NPCs alone pay nothing.
Role locks    Host, server, runner, coat check, security and VIP host are free;
              the bartender role costs 1,000 MOON,
              COOK and PASS 1,500, the DJ chips 2,500, or the BARTENDER, CHEF or
              DJ PASS (Kit.Profile.RoleLocks, ProfileLocks, WorkLocks; the
              UnlockRole action spends the MOON, never charging twice). No trial.
              A locked chip shows LOCKED with UNLOCK, its price (a MOON
              amount: the coin and the figure) and its pass.
              A profile with a saved shift in a role keeps it. STAFF use
              every role. A MOON unlock opens a role once the save accepts
              the charge, immediately in session-only play. A refused charge
              leaves the role locked. ProfileRoles checks access at the
              start and before credit. A guest can still take an unpaid
              DJ turn without the unlock.
Idle          A player with no job done and no move past WorkConfig.IdleMove
clock-out     for WorkConfig.IdleSeconds (300) is clocked out softly (the
              pill's last line CLOCKED OUT). A job a player took and left goes
              back to the NPCs after HoldSeconds (45); an open job no NPC can
              take is finished by the house after CoverSeconds (90).
Open          Nothing here has run in a place (the item 37 Play list). The goals
              tab's WORK goal line reads the attribute WorkGoal.attribute()
              names, GoalsNames.Attr.Work (wired; WorkHud passes GoalsNames in).


36. GUST DATA CENTRE (brief 91, phase one)
-----------------------------------------
From 151 MOONLIGHT call UP and select 152 NARAE inside the assigned
car. Leave by the lobby's south door and cross the angled bridge through
Operations to the suspended walk. Follow the promenade to the window
lounges. At the stair apron take car N down from W WALK to R RACKS
or descend the public stair. Return to W and cross back to the house
lobby for the ride down to the restaurant.

Source      docs/prompts/91-data-centre.md sets the stops and scope.
            See docs/detail-notes/narae-data-centre-design.md for the
            approved study and drawings. The seoul-core data_centre
            example exports docs/narae-captures/hall/GUST-layout.json
            to Build/DataCentreLayout (regeneration in its header).
            The exporter sets back the east stair foot for the shuttle
            approach. DataCentreNative converts upper U,V metres and
            height above Kit.DataCentre.MachineY into construction space
            before Build.onFrame places the Building.
Structure   Building.DataCentre.Frame takes the lower column heads and
            perimeter posts through spreaders to a transfer ring and
            girders under the upper pier grid. The junction cap and
            restaurant mega-deck stay intact. Only the house core
            retains the restaurant bearing, +30 degrees on the upper
            grid. Lifts holds its lobby and the separate upper-grid
            shuttle shaft. The house core presents a continuous oak
            wall at rack level, without a landing, door trim or signs.
            Car N keeps its own landing and controls on both levels.
Operations  Four steel hangers fork into the roof frame. Collars and
            through bolts secure the joints. Paired flanged girders,
            transverse heads and joists carry the room above the
            engineering tables. The curved glazing follows the rounded
            steel and oak edges of the floor and roof. Keep both
            portals clear through the room.
Doors       Rooms.Operations.Suspension holds NorthPortal and SouthPortal.
            Each Atomic model opens at the centre. Trucks roll on the
            header track. Clamps on opposite belt runs draw the marked
            glass leaves past fixed guides to stops. Keep the sill flush.
            Author and serve both doors open with noncolliding leaves.
            BuildNames.OperationsDoor owns the tag and attributes.
            Build.OnFrame preserves the portal-local open poses.
            ServerScriptService.DataCentreDoors uses the shared
            DataCentreDoor rules for approach from either side, hold
            and reopening. DoorMotion gives an expiring signed arrival
            time. DalbitShared.DataCentreDoorClient uses server time to
            slide the trucks and leaves and turn the pulleys locally.
            Missing or stale motion leaves the passage open.
Partitions  Building.DataCentre.Partitions separates the four halls.
            Hall 01 is northwest, 02 northeast, 03 southwest and 04
            southeast. Keep the roof visible above the eight-metre
            screens. Transfer steel ties the long walls to the frame.
            The lower panels form the backs of the D12 to D15 runs.
            End closures span the cabinet seams at H10 and A04.
            Six two-sided cassettes fit the actual Network mains. Each
            has two power passages, a fibre slot and two pipe glands.
Crossings   Seven crossings serve the walk, four the machine floor
            and one the east stair. Both approaches identify the hall
            beyond the door. Keep the grating open between the jambs.
            E02 and W02 use thin pocket skins and an offset track.
            S01 at the top landing retracts a full-width leaf south.
            S03 at the east rest retracts north. The other ten part
            centrally. All use the Operations motion contract. Serve
            them parked open. EnclosedPockets limits the sensor to
            approaches to the opening. At the east rest, measure
            height relative to the flight under the approaching player.
            Fixed pocket skins close the gaps between rail ends.
Walk        Use full-width open grating on every suspended walkway,
            including short runs, turns, junctions, crossings, bridge
            links, approaches and the lift apron (brief 91 item 8).
            DataCentreDecks groups the bearing bars and cross ties in
            separate unions. Keep sightlines open above and below.
            Retain narrow supports and edge guards. Leave out solid
            infill, centre plates and underlying slabs. Use invisible
            collision only where needed for continuous footing.
            Operations and the lounges have separate floors.
            Continue the bridge rails and bars beside the suspension
            posts without narrowing either Operations entrance.
            Each stair descent has a rest between flights and a smooth
            walking slope through the visible treads.
Rooms       Rooms furnishes Operations, the engineering tables below
            and the window lounges. W1 through W5 have dedicated
            machines for coffee, cold brew, hot tea, cocoa and barley
            tea respectively. Terminals and machines are physical
            fixtures only. Lift service is independent of the assistant.
Tables      Operations shows a relief of the centre and two service views.
            The machine floor has a cooling supply table west of Engineering
            and a Power B table to the east. DataCentreTables builds the
            cases and DataCentreRelief groups the illuminated drawings by
            finish.
Outlooks    seoul-facades uses the same study windows to cut the
            matching scenery behind the glass. The outer glazing,
            mullions and fins stay in place. Frame lines the reveals.
Plant       Racks clones compute, network and storage cabinets from
            native Parts and unions batched by finish, using stock
            materials. DataCentreLayout supplies the runs and cabinet
            schedule. Keep the individual fibre paths in the grouped
            geometry. DataCentreRackPlant builds the feeds, switch
            banks and cooling equipment.
            In Play, DataCentreRackClient starts DataCentreRackController.
            It hides distant FibreIDs and StrainRelief locally and
            restores them near the camera. DataCentreRackDetail owns
            both distance limits. Studio Edit keeps full detail.
Network     Building.DataCentre.Network carries two power busways,
            an open fibre ladder and paired supply and return pipes
            above the racks. DataCentreNetworkLayout defines the five
            routes and branches to every run. DataCentreNetwork builds
            the spans, fittings and identification bands. Its Supports
            model hangs from walk ribs, lounge pans and roof steel.
            DataCentreNetworkTerminals joins the plant outlets and row
            mains. Keep aisle clearances and row numbers visible.
Staff       DalbitNpcs.DataCentreStaff adds atmospheric workers
            under the built centre at runtime. A supervisor checks the
            Operations wall displays, a technician inspects B10 and an
            inspector walks beside the cooling plant. DataCentreStaffRounds
            sets their looks and stops. NpcAnimSlots publishes turns,
            walks and gestures for client playback. DataCentreRobot adds
            twelve Humanoid stations across the four halls. Each model
            carries its own clock offset and fibre targets. Nearby clients
            fit the NARAE shells and animate the inspection and turns
            from server time. The sensor leads each aisle turn while
            the torso sweeps over alternating steps. None of these
            workers has jobs, prompts, dialogue, player reactions or collisions.
Lights      Use DataCentreLight to aim local spotlights
            from carriers in Lights at controls, signs, selected rack
            faces, thresholds, crossings, stair flights, tables and
            machines. Narrow RackCable and PartitionSill beams pick out
            rack connections and dark sills. Flight beams cover the S03
            stair rest. Limit broad wash to keep darker gaps between
            pools. Retain fixture lights in Rooms and Lifts. Keep
            shared presets, global Lighting and the sky cycle unchanged.


37. PRIVATE RESIDENCE 1 (briefs 92 and 93)
------------------------------------------
Location    Workspace.Dalbit.Residence stands inside the third tier of
            upper GUST. The construction root is separate from Building.
Frame       ResidenceLayout uses the R031 working plate and the existing
            GUST column grid. ResidenceNative translates metres above
            the residential floor through DataCentreNative. In upper
            GUST, +U is east and +V is north. Sixteen transfer piers
            bear on the NARAE deckhead. The octagonal three-storey hall
            has four axial openings.
Core        The two banks of three face each other across the arrival
            hall. The upper landing takes the house lift spacing, with
            house plate +x toward -V and +y toward +U. LiftBanks finds
            stop 167, Private Residence 1, at Core.LiftLobby.LandingDoors
            when Kit.Residence.Enabled is true. Keep all six pairs of
            leaves and their seams together. LiftLobby.SlidingPortals
            holds the two automatic pairs at the corridor ends. They
            use the residence door drive independently of the landing
            doors. Each leaf is 380 mm deep and slides 1.25 m into its
            own pocket. Keep the jambs and pocket linings stationary.
            Residence93Shoes hides separate footwear beyond the two
            lobby doors and restores it on return or exit. Clothing
            textures and other accessories stay in place.
            Use the recessed shoe bench, key ledge and mirror beside
            the existing coat storage. Keep the lift axis clear.
Steps       A stone balcony with glass guards wraps around the oak core.
            Each stair has two flights with a supported landing between
            them. Both stairs link the Grand Hall and Balcony. The west
            guard runs continuously. Frame carries the flush oak floor
            at Kit.Residence.WestInfill beneath that side of the balcony.
Retained    Keep the hall, columns, Core, Steps, west infill, roof,
            reveal floors, view frames and Facade in place. GUST supplies
            the glass and exterior fins. Preserve H01 under Services and
            Detail.Services, the hall coffers and lighting, seasonal
            niches, benches, portraits and trees. Residence93FitoutSurvey
            pairs the retained gallery frames with their relief editions.
Fitout      Residence93Fitout.build gives each constructor its own folder
            under Residence.Fitout. DalbitShared.Residence93Plan owns
            the room bounds and the ring linking all four galleries.
            Build.Residence93Plan adds walls and door pockets.
            Architecture builds fixed partitions. Its RetainedTrim adds
            hall casings, glass clamps and window fittings. RoofJunctions
            overlaps the wall heads and slabs inside their solid courses.
            Both groups leave the saved structure intact. Finishes lays
            patterned floors and adds ceiling panels and general lighting.
            Whole dining staves and pier sectors use shared moulds.
            Borders and trimmed boards follow their individual cuts.
            Each fit-out shares one spray shape across the fitted planters.
            Each crescent shares its own curved profiles across its seats.
            Residence93NightLights guides the way under four promenade
            benches and nine vanities and along both hall stairs. The
            local dimmer follows the night interval and room controls.
Craft       Residence93Craft fits stationary details to existing surfaces.
            Residence.Craft groups them as Suites, East, South, Spa and
            Gallery. Gallery includes the grand hall grips, stair inlays,
            portrait mounts and scrolls. Preserve the original hosts.
            Carry the walnut grip and its support continuously through
            the stair and balcony turns. Art.HallRelief fits bent stems,
            petals, leaves and folded cloth to the four seasonal scrolls
            and four portraits. Preserve the original faces and hands.
            Tokyo's sitter wears a tailored office suit. The landscape
            above the west stair joins across six carved panels.
            These additions have no interaction, collision, touch, query
            or shadow. Only fixed architectural details take locks.
Structure   Residence93StructurePlan coordinates the openings in
            Frame.Floor and Shell.Envelope.GalleryCeiling with Structure.
            The spa deck has recesses for the lap pool, hot tub and plunge.
            Stairs lead to the east garden walkway, north library gallery
            and private retreat beneath the continuous roof.
            Opaque oak screens the upper reading room and its door.
            Its shared table seats five on the extension above the
            lower library. Each place has a reading light, power recess
            and bag storage. Keep the gallery landing and stair clear.
            Each of the four original slotted grates sits over its own
            trap. The lap pool has a separate perimeter overflow.
Suites      Four northwest suites share a lounge. Bedroom 02 opens
            directly into its planted FernStudy through a walnut pocket
            door. The northeast primary suite has two dressing rooms,
            a study and a sitting room below the retreat. Each suite
            has a bath and enclosed shower. In the primary dressing
            room the washer and dryer face the aisle beside the
            folding counter. Keep the tall linen case in its corner.
            The primary hearth sits at the open edge of the lounge
            rug facing the window sofa. CeilingOLED faces the king
            bed. Residence93OLED moves the flexible picture,
            side guides, ballast and linked backing around
            the reel in one streamed assembly. Use either bedside TV
            switch for the screen alone. The cinema switch also closes
            the bedroom blackouts and dims both bedside circuits.
            Switch it off to restore the individual settings.
            FernStudy has a framed oak floor, a specimen drawer,
            a botanical bench and a reading chair with footrest.
Windows     Residence93Sheers follows the exterior glazing returns.
            Fitout.ExteriorSheers serves windows outside the original
            seven double pockets. Use the individual rockers or the
            room switches for the translucent black sheers. The
            conservatory has separate upper and lower controls. The
            blackout at each exterior opening operates separately
            behind the sheer, between it and the glass. Include the
            narrow sidelights and upper glazing. Keep the cinema
            projection screen independent.
            Keep interior doors, partitions and stair guards clear.
East        Hall storage, laundry and prep rooms serve the household.
            The oak wall separates the conservatory from the salon.
            Use the free end to pass between them. Keep the dining
            doors separate. East also fits the library and both studios.
            The west walls of Studio A and the suite snug share one
            finished plane. Keep the 1.8 m cross-passage clear and the
            paper cabinet inside Studio A against the west wall.
            SkyGarden frames the pond from above. The skyline viewing
            ledge stays clear of the upper bridge.
            Freestanding timber screens separate the library from the
            ring. The open central threshold and side aisles lead to
            the reading groups and stair.
South       The ring bypasses the screened bar and quiet alcove. A
            concealed door leads through an acoustic vestibule to the
            listening room and DJ decks. Cinema, karaoke, record lounge,
            piano and wagashi settings are separate. All are self-service.
            The listening room has angled monitor stands, door seals,
            timber shelving and a record cleaning station. Use the
            nearby volume dials from the sofa and chaise. The turntable
            stays on its stand. Both cinema rows share the same floor.
            Keep the passage between them clear. The 6.32 m screen
            drops to 432 mm above the floor datum.
            Wall and armrest keys share the screen and blackout drives.
            SeatKeys includes the guest bedside TV keys and the primary
            sofa's hearth controls. Keep the original devices linked.
Wellness    The gym and bathing court share the same translucent tint
            across fixed panes and sliding entrances. Wellness fits
            the gym, changing area, showers, sauna, pool deck and
            plant room. Structure owns the basin linings.
            The fluted BathScreen rises a quarter higher from the
            finished floor with its light strip under the top edge.
            Dry lounge seating has leather pads on slatted timber.
            Lift-out grates cover the lap pool overflow. The used
            towel return and shoe bench flank the changing room.
            Residence93Buoyancy uses the fitted LapPool water sheet and
            submerged treads. Residence93Swim handles the local swimmer
            and Residence93Float supports loose assemblies on the server.
            The assembly centre must enter the basin. The pool uses no
            Terrain water. The jet bath and cold plunge keep their seats.
            Residence93PoolEffects adds local entry and surfacing ripples
            and fading tracks when a swimmer walks onto the nearby deck.
Cleaning    ResidenceVacuumClient runs one local machine on each of
            four stretches of the ring. The vacuums follow their routes
            without stopping or steering around players or obstacles.
            They have no collision. They turn into each lane while
            moving and reverse along the approach to dock.
            ResidenceService shares the work cycle and quiet interval
            with the three attendants. The pond, plant and dusting
            rounds use the data centre's robot design. On the server
            ResidenceRobotRoutes requests paths from PathfindingService
            and shares the checked routes through ResidenceRobotPaths.
            ResidenceRobotClient carries each walk through intermediate
            points, stopping for actual tasks and docking. Attendants
            pass through players without pausing or changing course.
            Keep all three cupboard backs and four vacuum
            charging bases flush with the permanent walls. Leave
            the approach to each contact clear. The garden vacuum
            passes the foot of the stair before joining its lane.
Doors       Residence93Doors builds single, paired and telescoping
            leaves in Doors. Each tagged portal streams with its Sensor.
            ResidenceDoorClient skips players outside the combined height
            range of the streamed sensors and their wake distances. It
            checks both approaches and moves the leaves
            along the sensor's local X axis. Keep the hall arches and
            house lifts independent. The fit-out has 49 portals with
            75 leaves. The lift corridor adds two pairs at the landing
            level, each with its own approach sensor. The 27 private
            doors require a deliberate request from either side and
            never lock. This includes bedrooms and their inner rooms,
            baths, WCs, the changing room, sauna and upper reading
            room. Residence93PrivateDoors makes closed private cores
            solid and watches the occupied passage until the door shuts.
            Manual travel eases into motion and slows to a stop in
            both directions. Shared entrances open on approach.
            DoorMarkers fits recessed diffusers at both faces of all
            51 fixed heads. Leave the reader trims clear. These markers
            use the surface finish and add no lights.
            ResidenceDoorAudio uses each nearby sensor for the motor
            and catch. The pitch, level and roller pattern distinguish
            single leaves, pairs, telescoping doors and heavy portals.
            A reversal keeps the motor running. The catch follows the
            actual end of travel. Both sounds follow the Effects slider.
            Reach the screened bar from the piano arch
            and the record lounge. Breakfast opens onto the garden.
Controls    Automatic doors open at a constant rate across approaches.
            Build.Residence93 and Residence93Names bind the fittings.
            ServerScriptService.Residence93 checks each request. Use
            the prompts by touch or keyboard. On desktop and laptop
            walk onto a seat to sit. Mobile keeps its Sit offer. On a
            bed F switches between SLEEP and SIT UP. Jump leaves the seat.
            Residence93Client selects one nearby control with a clear
            sightline. Residence93Stream shows vacant seat offers only
            on mobile when standing. It checks each occupied choice
            against the seated player.
            Residence93Seats requires both occupants to choose G to
            lean closer. WC seats support ordinary sitting only.
            Residence93Rest blends both ways from the displayed pose.
            Residence93Motion guides rigid fittings on temporary server
            rails. Residence93Fabric moves curtains and roller screens
            locally on the shared clock. Residence93Circuits controls
            scenes and devices. Record sleeves, drinks, sweets and
            microphones are decorative. The fixed turntable, mixer,
            decks and karaoke controls work independently.
            Residence93Client renders lighting and nearby water and fire
            effects. ResidenceMediaClient handles displays, door-dependent
            audio and a simulated mirror showing the local avatar and
            nearby fittings in a ViewportFrame. The active mirror keeps
            each fitting's reflected pose until the fitting moves or
            leaves the scene.
            ResidenceMix silences restaurant and exterior audio for
            the indoor listener. It keeps voice, apartment ambience and
            active devices audible and restores the current mixer levels
            on exit. The piano and listening room vinyl start on.
            Each can be switched off independently.
            ResidenceAmbience supplies quiet air, plant ventilation
            and local water at the west rill, winter garden and spa.
            The bedrooms, library and enclosed media rooms stay quiet.
            ResidencePrivacyAudio muffles the water, cleaning motors
            and door drives behind partitions. Opening a door gradually
            restores level and treble. Keep the upper study hushed.
            ResidenceMediaAudio routes decks and vinyl to the main
            stereo pair and nearby fill speakers in the listening room.
            TowerSound follows the rotated inner glazing from pool
            level to the shell roof and the higher hall ceiling.
            ThunderSound cancels pending strikes and stops active rolls
            inside that boundary and inside the data centre liner.
            Other data centre sounds and weather elsewhere continue.
Install     A Building rebuild leaves Residence alone. For the initial
            installation follow docs/detail-notes/93/install.md.
            For later changes survey the current Fitout and compare
            the detached preview against the released changes before
            swapping any groups. On initial installation Residence93Fitout
            checks the saved world rows in preflight. Its prepare step
            stages only the floor changes, gallery ceiling and Fitout.
            Compare the prepared rows and predicted total before release.
            Call the prepared install once with a fresh ServerStorage
            journal. Verify the installed rows and keep the journal for
            restore. Never clone or reframe the installed apartment.
            Residence93Finishes.buildMatchedFloors stages just Dining
            and Piers. Apply OnFrame once to that detached pair and
            keep their existing Fitout.Finishes.Floors parent.
            Build the H01 trim on a detached folder with
            Residence93Receiving.build and mount it separately as
            Residence.ReceivingDetail without moving the original fixtures.
            Residence93PickupCut archives the pickup links and removes
            their control metadata. Residence93PortalSwap exchanges only
            SlidingPortals. Residence93Craft installs one new Craft folder
            at the apartment root. Use a separate journal for each.
            Residence93DetailSwap prepares focused replacements
            against the installed groups. Check all diff pages and the
            world total before and after each exchange. For recovery
            follow docs/builders/b1.md newest first, using the owning
            module's restore entry point and matching journal.
            Notify the owner after installation and Edit checks.
            Wait for them to confirm saving before testing
            in MOONLIGHT Play. Stop afterward. Only the owner saves or
            publishes.
]==]
