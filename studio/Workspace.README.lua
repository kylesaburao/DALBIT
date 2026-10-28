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
             uploaded textures).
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
             6 (the two hidden UMBRA doors), 5 (lift doors).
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
Lower floor       16 clear. Solid perimeter walls inside the facade: no views.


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


5. MAIN FLOOR (+20) — ARRIVAL SEQUENCE AND ZONES
------------------------------------------------
Spawn             Inside the core: the lift lobby (spawn at plan 68, 138,
                  facing south). Dark stone floor and walls, brass lift
                  doors, a ceiling 14 above the floor, low and dim:
                  compression before release.
Core door         South face on the entry axis (x = 68). West of the door
                  the wordmark: a dark-stone plate with "달빛 · DALBIT" in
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
Light shaft       A tall slot (x 62-74, y 64-90) between the flights, from
                  the lower floor to the soffit: a cream lantern inside a
                  glass skin. It anchors the void; its hidden light comes in
                  phase 5.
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
                  9+), so from the foot you walk under the stair straight to
                  the bar; 12-wide walkways also run around both sides.
Glass bar         South of the stair, x 42-94, y 5-40, glass on three sides
                  to the ceiling, double glass door (x 48-60) under the west
                  flight, in line with the walk-under lane from the stair
                  foot; both leaves park inside east of the door. 12 clear
                  between the stair void and the glass; 12+ clear inside
                  between the door and the stools. Walnut counter with brass
                  edge, backlit back-bar along the south wall.
Communal grill    Long dark counter north of the core, embers and brass rings
                  along it, stools on both sides.
Bar lounge        East of the stair: five low tables, each with walnut seats
                  on all four sides, arranged around the centre column: four
                  south of it, one north of it, so 12-wide routes stay open
                  to the communal counter, the private rooms and the club.
Private rooms     Walnut rooms with glowing sliding screens (openings DOOR_H
                  high, screens with fit-out). North row (front y 204): four
                  rooms at x 5-50, 50-72, 72-94, 94-144; columns A3 and B3
                  stand as features inside the two wide end rooms. West side
                  (front x 36): four rooms. Tables seat 4.
Lift lobby        The core's lift lobby repeats on the lower floor, its
                  12-wide door facing south onto the stair foot.
Staff route       Service lift (north door) -> west lane -> under the
                  stair -> bar door.
ECLIPSE (club)    Behind solid walls under the portal and east wing, top two
                  thirds (north of the partition at y 80). Entry is a
                  2-stage door on the club axis (y 170): flush door in the
                  bar-lounge wall -> vestibule with coat check and security
                  -> inner door -> 12-wide lane -> the dance floor. The dance
                  floor IS the room: a sunken pit at -2 (two 1-stud risers),
                  x 176-214, y 134-206, lit floor, rail on the rim with step
                  openings on the axis and at north and south. The DJ
                  platform is against the facade wall: console facing the
                  pit, the DJ behind it with their back to the wall,
                  speakers closing both sides so guests cannot walk behind.
                  Supporting only: a small service bar against the west
                  wall and a VIP ledge to the south at +1 (x 166-206, y
                  82-126), railed on its north, west and east edges, with
                  the one riser at the 6-wide rail gap (x 186-192), and two
                  booths. This is a club, not a bar.
UMBRA (speakeasy) Bottom third, south of the partition. Two hidden 6-wide
                  doors: one in the bar-lounge wall (x 144, y 27-33), so
                  UMBRA can be visited on its own, and one from ECLIPSE at
                  the end of the club's south-west corridor. Bar against the
                  partition with a dim backlit back-bar, three armchair
                  groups, booths along the south wall.


7. MATERIALS AND COLOUR (built-in materials only)
-------------------------------------------------
Main floor        Warm stone and oak: pale Limestone / Sandstone, pale Marble
                  or Granite floors, Wood for oak, black Slate / Basalt
                  accents.
Lower floor       The same family one value darker: black tile (Slate),
                  charcoal concrete, walnut-toned Wood.
Structure         Raw board-formed Concrete (columns, stair, deck edges).
Kitchen           Stainless (Metal).
Accent            Brass / copper only (Metal or Foil, warm). Used as thin
                  lines, rings, trims, the wordmark.
Colour            No painted accent colours. Colour comes only from fire,
                  food and plants.
Palette (FROZEN since kit lock: changing Kit.Palette or Kit.Finish needs the
user's approval; built-in Material, Color3 RGB):
  Warm stone floor   Limestone      214,204,186  8 x 8 tiles, 0.1 joints, +/-3
  Portal paving      Limestone      200,192,178  8 x 8 tiles, same joints
  Oak                Wood           212,188,152  pale oak
  Walnut (lower)     Wood           104, 74, 52  private rooms, UMBRA floor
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
  Charcoal           Concrete        86, 82, 78  lower HWA + UMBRA walls, ceilings
  Black              SmoothPlastic   18, 18, 18  ECLIPSE walls, ceiling, floor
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
Kit.Finish names the entry each piece uses: grill rims Brass; lift lobby
BlackStone with Brass lift doors; lower HWA board-formed Charcoal walls,
Charcoal ceiling, BlackStone 16 x 16 tiles; UMBRA Charcoal walls and ceiling
(walnut panelling with fit-out), Walnut boards; ECLIPSE Black throughout;
private rooms Walnut; kitchen wall, counter wall and back upstand Stainless;
light shaft cream Fabric (the palette colour without its transparency, inside
the Glass skin); Upholstery (sofa cushions and backs, banquette cushions,
lounger cushions and backs, lamp shades) the same cream Fabric, opaque. Build
code
reads all of these from ServerStorage.DalbitBuild.Kit (Kit.Palette,
Kit.Finish).


8. FORM
-------
Orthogonal, on one grid. Curves only for signature elements: the cylindrical
mega-columns and the grill hoods. Furniture is chunky and rectilinear, no thin
spindly legs.


9. LIGHT
--------
Time of day       Fixed golden hour into dusk.
Rule              All architectural light is hidden: coves, wall washers,
                  glowing panels, the light shaft. The only visible fixtures
                  are the grill hoods / pendants and a few small brass lamps.
                  One warm colour temperature everywhere except inside
                  ECLIPSE (below).
Mood by zone      Main floor bright and open; lower floor dark and intimate;
                  club and speakeasy dimmest.
Light colour      255,196,140 (about 2800 K) for every light; a seated hood
                  warms to 255,176,112. The one exception is fire: grill
                  ember PointLights are 255,156,84.
ECLIPSE           The one zone exception, inside the club only: white-only
                  LED strips overhead, running north-south across the room,
                  with rave motion (strobes, chases, pulses) driven by the
                  music (DECISIONS F14). None of it is visible from HWA or
                  UMBRA.
Neon              The only self-lit material. Use it only recessed and at low
                  value (Glow and Embers in section 7); real illumination
                  comes from SurfaceLight / SpotLight / PointLight.
Lighting          FROZEN since kit lock: changing any value below needs the
(Lighting         user's approval. Technology Future. ClockTime 17.65 with
service)          GeographicLatitude 37.5 (Seoul): sun ~5 deg up, 14 deg south of west, grazing
                  the south facade. In Roblox the dusk sun swings toward +Z
                  (plan south) as latitude rises above ~23.4, so latitude is
                  the knob for sun azimuth. Brightness 2.2, Exposure 0,
                  Ambient 62,56,54, OutdoorAmbient 120,106,98,
                  ColorShift_Top 255,206,160, EnvironmentDiffuseScale 1,
                  EnvironmentSpecularScale 0.6, GlobalShadows on.
                  Atmosphere: Density 0.35, Offset 0.2, Color 226,180,136,
                  Decay 150,120,110, Glare 0.6, Haze 2.6. Sky: default
                  skybox, StarCount 0. Bloom: Intensity 0.5, Size 24,
                  Threshold 1.8. SunRays: Intensity 0.05, Spread 0.5.
                  ColorCorrection: Saturation -0.1, Contrast 0.05, Tint
                  255,248,240. No DepthOfField.


10. GREENERY
------------
Lush in the wind portal (lawn, planters, trees). Indoors, one quiet gesture
per space at most.


11. HERO OBJECT: THE GRILL TABLE
--------------------------------
Main floor        12 x 6 dark stone top (Basalt / Slate), one central grill,
                  seats 6 (three per long side). Indoors a matte black
                  cylindrical hood with a brass ring hangs from the oak raft;
                  it is also the table's pendant light.
Portal            Same table, long axis north-south, with a freestanding
                  horizontal vent along its axis instead of a hood.
Lower floor       Private-room tables are 8 x 5 and seat 4.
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
in the hall. Lower floor: walnut high-backed banquettes and seats. Lounge:
low cream-upholstered sofas on oak. Portal cabanas: oak frames with cream
fabric that sways in the wind. Portal ends: oak loungers with cream cushions,
long dark-stone benches.


13. MOTION
----------
Always slow and small: facade fins drift with the sun, cabana fabric sways,
hoods and vents respond to seating, air taxis glide on fixed routes.


14. SOUND
---------
Zoned: muffled hum in the lift lobby; water and the DJ in the entrance hall;
sizzle and quiet music in the dining zones; wind and leaves in the portal;
deeper, slower music and bar sounds on the lower floor; the club's set behind
its doors; low and close in the speakeasy.


15. UI AND BRAND
----------------
UI is minimal and editorial: off-white and charcoal panels, thin brass rules,
clean sans-serif with a Korean typeface for headings, food-photograph item
cards. The brand is a discreet brass wordmark, "달빛 · DALBIT" (Korean +
Latin), at the core door and on the host desk (brass text on a dark-stone
plate) and on the mega-deck band facing the city. It is the only sign in the
building: the venue names HWA, UMBRA and ECLIPSE appear only in the UI.


16. SKYLINE (2100)
------------------
Part-built block megatalls at a distance with sky bridges and green junction
floors, warm window lights coming on, sparse slow air-taxi traffic on fixed
routes, fading into atmosphere.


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
                Kit.Palette and Kit.Finish (section 7), light colours (9),
                Kit.Detail (every finish dimension, light value and seed, one
                entry each; derived entries such as VENT_BRASS and
                FRONT_SET computed from others), part helpers (box, boxAt,
                cylinder, segment, subtract, light, folder, chunk).
     Snapshot   one sorted line per part and light, with a checksum: proves
                two builds identical (docs/TOOLING.md).
     Build      Build.building(root) builds, in order: the shell plus the
                slice's interior, one folder per system in Build.SYSTEMS
                (Build.system(root, name) builds one); the fit-out, one zone
                folder inside its system's folder per entry {system, zone}
                in Build.ZONES (Build.zone(root, system, name) builds one
                without rebuilding its system; two zones are named Dining);
                the props, a Props folder inside the zone's folder per entry
                in Build.PROPS (Build.props(root, system, name)).
                Build.slice(root) still builds the vertical slice (the
                regression gate). Both read Plan + Kit alone, through
                parametric constructors:
       Structure  slab, megaDeck (one edge, the slice), deck (bodies with
                  their own tops, edge bands along x or y), megaColumn,
                  cruciform (bands, brass rings)
       Facade     facadeBays (glass, sill, head, mullions, fins; corner
                  mullion owned by one facade; glass-only option), glassLine
                  (any openings, jambs, head, transom, parked panels, both
                  ends, stacked panels), portalEnd (balustrade + invisible
                  wall, either end), balustrade (shoe + glass on a run)
       Surfaces   tileField (any grid; holes), boards, sheet, lawn, minus
       Walls      wall (openings, hidden doors that read as wall and can be
                  walked through, optional board bands), bands, door
                  (swung, pocket or closed leaves)
       Core       floor (outer walls with doors, lift lobby, lift doors,
                  lobby floor and ceiling; one floor per call)
       Stair      stair (flights, landing, sloped waist, glass guards, void
                  balustrade, light shaft)
       Raft       raft (with cut-outs round columns: fascia, recessed
                  brass line, hangers moved clear), raftLights (carriers
                  round the cut-outs; lights flag), soffit, soffitLights
       Furniture  chair, grillTable (12 x 6 or 8 x 5, hood or vent,
                  seating response, lights flag, each long side chairs,
                  none or a caller's seat builder), tableGeometry (shared
                  with the table settings), cabana
       Fitout     block (recessed kick, panel seams, brass line), wordmark,
                  channel, standingTable, sofa, loungeTable, lamp,
                  banquette and banquetteSeat, tree (seeded, angular,
                  optional foliage), counter, doors, appliance, displayCase,
                  troughHood, trough (planter), lounger, bench
       Props      tableware, cookware, food, bottles, menus, DJ gear and a
                  grill table's setting; every prop a plain block or
                  cylinder, decor (no collision, no touch), no shadow
       SeatResponse  Script template cloned into every grill table: hood
                  drop or vent rise, light warming where a HoodLight
                  exists.
   Lights: grillTable and raftLights build their lights only with the lights
   flag (default on). The slice's tables and raft keep theirs; every other
   table and raft is built as fixtures and invisible carriers without
   lights, which phase 5 adds.
   Build code holds no plan coordinates or finish values: layout changes go
   into render_plan.py (then re-export Plan), finish changes into Kit.
5. Rebuild: build into a sibling folder from a fresh clone of DalbitBuild
   (require caches modules), a snapshot after each system, zone and props
   step compared with an unparented build, then, with the user's approval,
   move the old Building to ServerStorage as a backup before any gate and
   rename the new folder. Recipes in docs/TOOLING.md.
6. Players may climb (binding, the user's rule for every phase): "Please
   don't over engineer anti jump. Let players stand on tables." "This is a
   game, keep it fun. Preventing standing on tables is restrictive." Build no
   anti-climb or anti-jump measures. Barriers go only where the plan needs
   them: the envelope, the edges, and access to rooms and back-of-house (such
   as the kitchen's west upstand). Ask the director before building any
   other restriction.


18. CURRENT BUILD: SHELL AND MAIN-FLOOR FIT-OUT
-----------------------------------------------
Workspace.Dalbit.Building, built by Build.building: the whole 240 x 240 plate,
both floors, with the main floor, portal and east wing fitted out. 5,542
parts, all anchored, and 10 lights (snapshot 5,552 lines, checksum 164796100;
studio/snapshots/building.txt takes this baseline after the phase 3 review).
The fit-out adds 2,826 parts over the shell. One folder per system; the
fit-out sits in zone folders inside them, props in each zone's Props folder:
  Structure  Mega-decks below (-12..0, dropped under the dance pit) and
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
             mullions (0..16) all round in front of the solid walls, with
             fins 0..16 under the open portal.
  Main       8 x 8 stone floor (the slice bay's field unchanged plus the rest
             of the interior, its tiles trimmed to the channels), the south
             oak raft and the two slice tables in Furniture (both with the
             seating response and their hood and ember lights), the
             kitchen's east wall (12 high) with its door leaf open flat
             against it. Zones (parts): Hall 57 + Props 8 (host desk and
             wordmarks, DJ, channels with cubes, standing tables; DJ gear,
             menus), Lounge 56, Dining 939 + Props 390 (core-side and north
             rafts, 24 grill tables, the banquette; table settings),
             Kitchen 90 + Props 170 (kitchen raft, counters, cooking line,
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
             facade). Zone: Dining 388 + Props 120 (the wing raft round
             C1-C3, eight grill tables; settings).
  Lower      Floors (HWA BlackStone 16 x 16 tiles, UMBRA Walnut boards,
             ECLIPSE Black); the dance pit (riser, step at -1, floor at -2,
             glass rim rail on the step with the plan's three openings); the
             VIP ledge (+1, glass rails outside its north, west and east
             edges, open at x 186-192); perimeter walls (each run in its
             zone's finish) behind the facade; the bar-lounge wall and the
             ECLIPSE/UMBRA partition built in halves, one finish per side;
             the vestibule with the flush and inner doors open flat against
             the walls; both UMBRA hidden doors (panels that read as wall,
             CanCollide off); the private rooms' walnut walls with their
             screen openings; the glass bar; ceiling skins per zone.
  Lighting   The slice's raft lights and the portal soffit light lines for
             the full length (three lines).
  Spawn      LobbySpawn: plan (68, 138), facing south.
Every grill table (40: 26 indoor, 6 terrace, 8 east wing) has the seating
response. The shell's lines equal the full-shell build except the slab
recess, the floor tiles trimmed to the channels and the slice terrace grill's
vent (VENT_Z, VENT_T, VENT_BRASS); the shell's lawn chunk is named LawnBed.
Outside the building: Workspace.README, ServerStorage.DalbitBuild (Plan, Kit,
Snapshot, Build with Structure, Facade, Surfaces, Raft, Furniture, Walls,
Core, Stair, Fitout, Props, SeatResponse), ServerStorage.Building_PreFitout
(the full shell before the fit-out, a backup kept until the director's review
and the user's approval to delete it), Lighting (Sky, Atmosphere, Bloom,
SunRays, ColorCorrection).


19. OPEN ITEMS
--------------
- Lower-floor fit-out (phase 4, DECISIONS "Fit-out design" F13-F21): the
  glass bar's back-bar, the communal trench grill, the bar lounge, the
  private rooms and their screens, ECLIPSE (strips, DJ, VIP booths, service
  bar), UMBRA and its bookcase doors (both hidden-door openings have clear
  floor behind them).
- Lighting (phase 5): the lower floor, the lift lobby and the light shaft
  have no lights yet, so they render dark. Phase 5 inputs from the main
  floor: the two wordmarks are illegible until lit (their SurfaceGui keeps
  LightInfluence 1, the user's choice, so the text is lit like the plate;
  with LightInfluence 0 it renders, Hangul included); the channel water
  reads black; the new grill tables and rafts are built with lights = false
  (fixtures and carriers only), so only the slice's tables and raft and the
  portal soffit lines are lit.
- The second VIP booth in the plan (x 192-208) overhangs the VIP ledge
  (x 166-206) by 2: move the booth or widen the ledge in phase 4.
- North private room 4: its table (x 102) keeps 6.0 to column B3 but only
  3.2 to the room's west wall; its north side is reached past the east end.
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
- ServerStorage.Building_PreFitout, the shell before the fit-out, stays until
  the director's review and the user's approval to delete it.
- Ordering flow and staff roleplay mechanics are not designed yet.
]==]