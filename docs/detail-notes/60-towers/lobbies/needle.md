# 바늘 NEEDLE: the grand lobby

The lobby planner for NEEDLE, for director-1 (brief 60 item 17, "Grand lobbies first"). This is a design to build from,
with every number given. It went through three Sonnet judges; "Judge notes" at the end says what each
raised, what changed and where a judge was not followed.

**Sources:**
- brief 60, including its later "layered material palette";
- NEEDLE's module, spec and plan on `origin/b3-60-needle` (`seoul_tower_needle.py`, `_spec.py`, `_plan.py`);
- the lift module (`seoul_towers_lift.py`);
- the old design lobby (`seoul_towers_lobby_design*.py`);
- brief 42's answers 87 to 107;
- the kit's lattice rule (`seoul_towerkit_lattice` on b2's kit branch).

**The frame.** Every position is in NEEDLE's own frame:
- the origin is the tower's centre on the lobby floor;
- x points to the east face, away from the drum, so the drum side is -x;
- y points to the north face;
- z is up from the lobby floor. z 0 is the street and the concourse floor at the joint (the old plan's `floor_top`, 0).

**Fixed numbers this design is built on** (read from the code, not chosen here):
- **The shaft at the foot:** 550 square, corner chamfer legs 82.5 (15%). Its main faces are at ±275 and each is 385
  wide. At z 67 it is 547.3 wide.
- **The collar:** 25 proud (Kit `COLLAR_PROUD`), from 0 to 67 (`COLLAR_TOP`, the drum's top).
- **The fins:** 120 thick, on each face's middle.
  - The east fin projects 140 at the foot and about 135 at 67.
  - The west (drum-side) fin starts at 67.
- **The street door:** `door_cut` puts it on the east face beside the east fin, at y +85 to +99 (the fin's half, 60,
  plus the collar's 25). It is 14 wide (`ENTRANCE_W`) and 10.5 tall (`DOOR_H` plus `FIN2_W`).
- **The lift core** (`seoul_towers_lift`, `DESIGN_CORE_OFFSET` 0, 0) is on the centre:
  - 23.5 along x by 30 along y, two cars at a 10.5 pitch;
  - the hall opens east: the lift wall's face at x +2.25, the hall's mouth at x +11.75, the hall y -13 to +13;
  - the doors 5 wide by 8.5 tall, at y -10.5 to -5.5 and 0 to +5;
  - the hall's ceiling at 14 (`LOBBY_H`).
- **The stops:**
  - L at z 0 reads 로비 LOBBY.
  - The terrace stop at z 67 (`storey(67)` is 5) reads 5층 테라스 TERRACE.
  - The sky deck at 2,660 reads 전망대 SKY DECK. `storey(2660)` gives 200 today, but 2,660 sits on the rounding boundary
    (199.5), so the figure is quoted from the lift row at build.
- **The drum opening (the passage):**
  - about 147 wide (y -73.5 to +73.5), exit 12 to exit 1 at ±15 degrees (answer 91; the joint's rule, the exit angle
    plus (EXIT_CLEAR / 2 + OPENING_FRAME) / GLAZING_R);
  - head 26.67 (`JOINT_HEAD`);
  - the stone joint block over it from 27.67 to 67, and the collar's white band at 27 to 30.
- **The portal megacolumns** (s3's rig envelopes):
  - 14 square, at about x -289 to -275 and y ±43 to ±57, rising to about 122; foot zones 18 square from 0 to 5.1;
  - they stand in the collar band, just outside the shaft's drum face, and in the drum-side fin above 67;
  - the tower's placement is not implemented yet. The x figures come from b3's spine point (x 1846, which puts the
    centre near plan x 2254), so they are **to confirm at placement**.
- **House values:**
  - stair risers 1, treads 3 (`Plan.STAIR_RISER`, `STAIR_TREAD`), flights 12 wide (`STAIR_W`);
  - the house guard: 3.5 tall, a stone shoe, glass and a brass rail;
  - a primary route 12 (`CLEAR_PRIMARY`), an aisle 6 (`CLEAR_AISLE`), the house door's height 10 (`DOOR_H`);
  - the ajasal lattice on a 12 cell (`LATTICE_CELL`) with a 1.2 bar, slots 14 (`SLOT_W`), piers 28, the skin's pitch 42.

## 1. Concept: the needle and its thread (바늘과 실)

NEEDLE is an obelisk held by four buttresses. Its lobby is that stone carved hollow along the buttresses' four axes into
a cross. At the crossing stands a pale granite needle banded in dark giwa metal: the lift core, clad as NEEDLE in miniature. A stair winds round the
needle like thread and ends at the lifts' terrace stop.

How it expresses NEEDLE, and why it differs from its siblings:
- **The fins become the plan.** Each buttress outside has an arm inside on its axis. The four arms meet at an octagonal
  crossing, the shape of NEEDLE's crown tiers. GUST (turning blocks, wind) and SKY GATE (a frame and an opening) are
  neither axial nor centred. NEEDLE's lobby is both, and vertical: one object in the middle, everything aimed at it.
- **The needle is the tower in miniature:**
  - a 72-square granite shaft (the tower's own pale TowerStone) with the tower's 15% chamfer;
  - cold cyan lines up its four chamfers, as the tower's chamfer lines run outside;
  - dark giwa-metal bands where the thread's landings tie on: the pagoda roof stones in miniature, each with NEEDLE's
    dark bronze accent lip.
  The dark thread winding up the pale needle, with its warm line, is the lobby's strongest contrast.
  The lift hall is cut into its east face as a tall slot, **the eye (바늘귀)**. Going up means passing through the
  needle's eye.
- **The skin turned inside out.** Each arm's walls carry the facade's rhythm: 28-wide stone piers at a 42 pitch with
  14-wide slots between them. The slots open into low aisles below and glow with the ajasal lattice above. The warm hanji
  glow seen outside is seen from inside.
- **Carved, not open-plan.** The four corner quadrants of the base stay solid: the tower's service and structure. Only
  the cross is public floor. The old lobby failed as one open floor round a lift. Here every public square stud belongs
  to an arm, an aisle, the crossing or a threshold, each with its own height, light and use.

## 2. Envelope and section

### Plan, at z 0

| Space | Extent (x, y) | Clear height |
|---|---|---|
| Crossing | the octagon \|x\| ≤ 112, \|y\| ≤ 112, \|x\| + \|y\| ≤ 184. Main faces 144 wide (±72); four chamfer faces 56.6, the crossing piers | 100 |
| East nave | x 112 to 196, between pier lines (faces at y ±60, backs at ±72) | 100 |
| West, north and south naves | the same section on their axes, \|axis\| 112 to 196 | 64 |
| East and west aisles | y ±72 to ±112 beside those two naves, \|x\| 112 to 196 | 27 |
| North and south niches | the slots beside those two naves, recessed to \|x\| 84 | 64 |
| Narthex (arrival) | x 196 to 255, y -112 to +112 | 27 |
| Threshold (stadium) | x -255 to -196, y -112 to +112 | 27 |
| North and south end walls | the naves end at y ±196 | wall |
| Corner quadrants and every volume not named here | outside the spaces above | solid, not built inside |

**Closed volumes**, stated so no builder leaves them as rooms:
- the corner quadrants from 0 up;
- over the aisles, narthex and threshold from 30 to 67;
- behind every lattice screen (the glow panel is the slot's back);
- over the west, north and south naves above their 64 to 67 slab;
- the crossing piers except the north-east pier's landing at 67.

They are mass. Their faces are the lobby's walls, and nothing behind them is built.

**The interior lining** stands at ±255 on the east and west faces: 20 inside the shaft line, the glass's 8 plus a
12-thick lining. The skin's glass is never seen from inside.

**Public floor** (about 131,000 square studs, 45% of the base's 288,900):
- crossing 47,000;
- the naves between pier faces, 4 × 120 × 84: 40,300;
- the east and west aisles, 4 × 40 × 84: 13,400;
- the slots open to the aisles and the niches: 4,000;
- narthex and threshold, 2 × 59 × 224: 26,400.

### Levels

| z | What |
|---|---|
| 0 | the whole public floor, level with the concourse at the passage |
| 24 | the thread's first landing, at the needle's south-west corner |
| 26.67 | the passage's head, and the street portal's head if question 1 is yes |
| 27 to 30 | the soffit slab over the aisles, narthex and threshold, on the line of the collar's white band and the drum's band (27 to 30) |
| 48 | the thread's second landing (north-west) |
| 52 to 64 | the stone beams across the west, north and south naves at each pier pair, and the lantern's transfer beams |
| 64 to 67 | the slab over the west, north and south naves |
| 67 | the terrace level: the lift's 5층 stop, the thread's top run, the platform round the needle, the bridge, the pier landing, the terrace gallery and its corridor |
| 88 to 100 | the beams across the east nave; the crossing's coffered ceiling at 100 |

### Section notes

- **No full mezzanine.** A second floor plate would be a second empty floor. The upper places people stand are:
  - the thread's landings at 24 and 48;
  - the 67 platform;
  - the bridge;
  - the terrace gallery, which looks into the east nave through its slots like a cathedral's triforium.
- **The collar and the datum.** The 0 to 67 volume sits inside the collar. The 27 to 30 soffit line matches the collar's
  white band and the drum's band, so the joint reads as one datum inside and out.
- **The crossing and the east nave rise to 100,** past the collar's top. This volume is interior: the shaft stands to
  3,000 above it, and the collar only bounds the exterior.
  - It is needed: the terrace stop at 67 is in the needle at the crossing, so the thread's top, the platform and the
    bridge must stand in open air.
  - Over the north, south and west mouths of the crossing, 64 to 100 is a band of lit ajasal screens, **the lantern**:
    the crossing's main light and the lobby's vertical climax.
  - The needle passes through the crossing's ceiling at 100 in a 2-wide glowing ring, as if it carried on up the core.
- **Proportions** (width : height):

| Space | Width × height | Ratio |
|---|---|---|
| Crossing | 224 × 100 overall; 144 × 100 between its piers | 2.2 : 1 overall; 1.4 : 1 between its piers |
| East nave | 120 × 100 | 1.2 : 1 |
| Other naves | 120 × 64 | 1.9 : 1 |
| Slots | 14 × 34 | 1 : 2.4 |
| Piers | 28 × 64 or 100 | 1 : 2.3 to 1 : 3.6 |
| The eye | 26 × 52 | 1 : 2 |
| Aisles, narthex, threshold | 40 or 59 × 27 | low on purpose: the compression before each release |

## 3. Arrival and procession

### The east door (the street, the promenade's north link)

- **Outside:**
  - The north promenade link reaches NEEDLE's walk along the east fin's north flank. The fin projects 140 there, a stone
    wall on the visitor's right.
  - The door sits in the re-entrant corner where the fin meets the east face.
- **The canopy** springs from the collar's face at x 300:
  - 14 deep (x 300 to 314, `CANOPY_D`) and 30 wide (y +85 to +115, `CANOPY_W`), butting the fin's collar wrap at y 85;
  - its underside at 27 and its top at 30, level with the collar's white band;
  - a TowerGlow strip along its outer underside edge;
  - a TowerBand fascia carved 바늘 NEEDLE, letters 2 tall.
- **The opening:**
  - Today it is 14 wide by 10.5 tall, at y +85 to +99. Question 1 proposes a portal 22 wide by 26.67 tall: `door_cut`
    starts at the fin's collar wrap (y 85), so the extra width runs north to y 107, under the canopy (y 85 to 115). Its
    head is on the passage's head line.
  - The reveal runs through the collar, the skin and the lining, about 45 deep (x 300 to 255): a deep stone threshold,
    a TowerBronze frame on its outer face, the glass leaves parked open inside it.
- **The narthex:**
  - Inside, the visitor stands in the narthex: 27 high, 59 deep (x 196 to 255) and 224 long (y -112 to +112).
  - Straight ahead, west along the door's own width (y 85 to 99), runs a clear band through the narthex and down the
    middle of the north-east aisle.
  - It ends 143 away on the north-east crossing pier's east face. There a lit lattice panel (14 wide, z 2 to 22, over a
    stone ledge) closes the view.
  - The needle is **not visible from the door**, by design. The line from the door (x 255, y 92) to the eye (x 36, y 0)
    crosses the nave's last pier (x 168 to 196, y 60 to 72).
- **The concierge (안내 INFORMATION)** stands in the narthex south of the door, facing it:
  - a TowerPlinth counter 24 long (x 224 to 248), 4 deep (y 40 to 44) and 3.6 tall, set 2 clear of the turning route;
  - a TowerBand top edge and a TowerGlow strip at its kick;
  - a NEEDLE accent-metal line along its front at 3, and no seal: an 8-square seal can't fit a 3.6-tall front, and
    바늘's strokes would not read at that size. The great seal is the lobby's one large seal;
  - behind it, a back counter (x 224 to 248, y 32 to 34) and a staff spot at (236, 37), kept clear for a host NPC if one
    is added later (none in this design).
- **The turn onto the axis.** The visitor turns south along the narthex's west edge (x 196 to 222, 26 clear) to the
  nave's mouth at x 196. There the whole sequence opens at once:
  - the nave rises from the narthex's 27 to 100;
  - its two pier pairs step down to the crossing;
  - the needle stands 160 away, its eye glowing at the bottom, the thread winding up it, the lantern above;
  - behind the visitor, high on the nave's east end wall, is the great seal: 24 square, z 60 to 84, centred on the axis,
    its face on the wall at x 196, red with white 바늘 strokes, facing the needle. Its top stays under the last beam's
    underside (88), and it is clear of the narthex soffit (27 to 30) below.
- **The welcome wall** is the narthex's east wall between y -60 and +60 (the east fin's root behind it):
  - TowerFin limestone;
  - a lit ajasal screen 120 long by 16 tall (z 4 to 20);
  - 바늘 NEEDLE plates 4 tall at z 21 to 25, centred;
  - a stone ledge 1.4 high under the screen.
- **The narthex trees** stand at (245, ±66), either side of the welcome wall.
- **The twin niche.** South of the welcome wall, a recess the door's size (y -85 to -99, 24 tall, 6 deep) holds a lit
  lattice panel (14 by 24) over a sitting ledge (14 by 3 by 1.4), so the east wall is symmetric about the fin inside.

### The stadium (the concourse joint)

- **The passage** through the threshold's west wall:
  - 147 wide (y ±73.5), 0 to 26.67;
  - about 50 deep: from x -255 to the drum's seam, at about -303 on the axis and about -314 at its ends;
  - its soffit is the stone joint block's underside, lined in TowerBand giwa metal, with a TowerGlow slot 2 wide along
    its middle.
- **The two megacolumns** (s3's steel, unclad, 0.1 clear of every lobby part) stand in the passage at y ±50. They frame:
  - a central way 86.8 wide (82.8 between the foot zones);
  - two side ways 16 wide (14.1 at the feet).
  This is answer 90's "two great columns framing the way into the stadium".
- **Stadium exits 12 and 1** open into the passage's outer ends, in the side ways (answer 91).
- **Coming in from the concourse:**
  - the threshold (27 high) releases into the west nave (64);
  - at its end the crossing opens, with the thread's second flight climbing the needle's west face, facing the visitor;
  - the eye is on the east face, so the visitor walks round the needle through the court.

### The passage through the collar

The passage under the joint block is the only opening on the collar's drum side. The street door is the only other
opening in the collar. The terrace door at 67 is above the collar's top (section 4).

### The sequence, door to lift

| Step | Space | Clear height | Light |
|---|---|---|---|
| 1 | canopy | 27 | glow under its edge |
| 2 | the 45-deep reveal | 10.5, or 26.67 with question 1 | |
| 3 | narthex | 27 | downlights, the north-east aisle's lit end panel ahead |
| 4 | the desk, the welcome wall | 27 | the welcome wall's glow |
| 5 | the nave's mouth | 27 to 100 | **the release**: the needle on axis |
| 6 | the nave | 100 | slots glowing either side, lit cases in the piers |
| 7 | the crossing | 100 | the lantern overhead |
| 8 | the queue, the eye | 52 | the eye's lattice over the doors |
| 9 | the lift hall | 14 | the doors' spots |

## 4. Lift hall and the way to the terrace

### The bank

The module's bank, unchanged in plan:
- two cars, 1호기 (door y -10.5 to -5.5) and 2호기 (y 0 to +5), each 5 wide by 8.5 tall;
- the lift wall's face at x +2.25, the hall to its mouth at x +11.75, 26 wide (y -13 to +13), ceiling at 14;
- the call panel between the doors and the directory in the bay past door 2 (y +7.5 to +13), where the module places
  them.

### The eye

A slot in the needle's east face frames the hall:
- 26 wide (the hall's width), from x +11.75 to the needle's face at x +36: 24.25 deep, 52 tall;
- below 14 it is the hall's approach floor, in front of the hall's own 7.5 clear;
- from 14 to 52 its back wall, over the hall's ceiling, is a lit ajasal screen 26 by 38;
- its sides are lined in TowerStone, with a NEEDLE accent-metal edge round the face;
- 승강기 LIFT is carved over it at z 54 to 58, 18 wide.

### Re-cladding the hall (no wood)

The module clads the hall's returns and ceiling in walnut. For NEEDLE, and by the director's call all three towers, the
cladding becomes:
- TowerStone returns with a TowerBronze base strip;
- a TowerBand (dark giwa metal) ceiling with the module's glow slots in TowerGlow;
- the LiftDoorSpots kept.

This is a change to `seoul_towers_lift`'s cladding finish set, made once by its owner. If it lands after the lobby,
the lobby builds TowerStone return linings and a ceiling panel `COPLANAR_SET` clear of the walnut, and removes them when
the module changes.

### Queuing

- The eye's 24.25 of approach.
- A queue zone in front of the needle, x +48 to +72 by y -13 to +13, marked by a TowerBronze border flush in the floor
  and kept clear.

Together that is about 48 by 26 for two cars. No furniture or route crosses it. The thread's foot (the south-east corner
square) is 23 away.

### Stop labels

The lift module's displays and directory read:
- L 로비 LOBBY;
- 5층 테라스 TERRACE;
- 200층 전망대 SKY DECK (the figure from the lift row).

### The terrace stop at 67

- The module's landing at z 67 stacks over the lobby's: its hall at x +2.25 to +11.75, ceiling at 81.
- An upper eye, 26 wide and 20 tall (67 to 87), opens east.
- Its floor runs on, one deck, from the hall's mouth (x 11.75) out to the platform's edge at x 48.

### The route from the terrace stop to the terrace

1. **The platform.** The 67 deck round the needle's east side, x 36 to 48 and y -48 to +48, filling to the needle's
   chamfer faces at its corners.
   - Guarded (the house guard) along x 48, except where the bridge leaves, and along its south end (y -48).
   - It joins the thread's top run on the north side.
2. **The north-east corner.** Its outer corner is cut on the line x + y = 86.1: an edge 14 long, square to the
   diagonal, where the bridge's deck meets it flush.
3. **The bridge:**
   - a deck 14 wide (12 clear between the guards' 1-wide shoes) on the diagonal x = y, from that edge to the north-east
     crossing pier's face (x + y = 184): 69.2 long;
   - a TowerPlinth deck on a TowerBand box girder 3 deep, TowerBand under;
   - house guards on both sides, and a TowerGlow line under each deck edge.
4. **The pier door:** 12 wide, 67 to 81, centred at (92, 92) in the pier's chamfer face.
5. **The pier landing.** A triangular room inside the north-east crossing pier at 67, its walls 4 thick, so the room is
   about 26 on its short sides.
   - Its exit is a 12-wide opening (y 88 to 100, 67 to 81) in its east wall at x 108 to 112, its north edge flush with
     the gallery's back wall (y 100). The room's inner corner is at (108, 108) and its door wall's inner face lies on
     x + y = 189.7. A 12-wide path enters square to the door, turns 45 degrees and leaves square to the exit, with the
     room's floor on both sides of it.
   - A lit lattice window (14 by 10, z 70 to 80) sits on its north wall.
   - There is no furniture: the room is a passage.
6. **The terrace gallery:**
   - 28 deep (y +72 to +100), x +112 to +196, its floor at 67;
   - its floor stands on the closed mass over the north-east aisle;
   - its back wall is at y 100, its ceiling the nave's at 100 (TowerBand);
   - it is open to the east nave through the two north slots (x 112 to 126 and 154 to 168, z 67 to 100), behind house
     guards;
   - two stone ledges (24 by 3 by 1.4) stand against its back wall at x 128 to 152 and 170 to 194, opposite the piers.
7. **The corridor.** From the gallery's east end wall (x 196, a 14-wide opening at y 85 to 99):
   - 14 wide (y 85 to 99), 14 tall (67 to 81), x 196 to 255;
   - standing on the closed mass over the narthex;
   - a lit ajasal band 56 by 10 (z 69 to 79) on its north wall, TowerStone pilasters every 42 on its south wall.
8. **The terrace door:**
   - on the east face directly over the street door (y +85 to +99, z 67 to 77.5, the street door's size);
   - glass, its leaves parked;
   - the skin's cut for it is a `door_cut`-style cut at z 67, with the opening left open.
   - It opens onto the terrace ledge's north-east run, between the east and north fins: about 330 of ledge across the
     east face, the north-east chamfer and the north face.
   - Whether the ledge also wraps the fins' toes is the collar's and the terrace's matter. This door works either way.

## 5. Structure as architecture

- **The core is the needle.** The module's 23.5 by 30 core is clad as a 72-square shaft with 15% chamfers (legs 10.8):
  main faces 50.4, chamfer faces 15.3.
  - It rises from 0 through the crossing's ceiling at 100.
  - It is built of TowerStone courses 12 high, with TowerJoint joints (0.4 tall, 0.3 deep, brief 60's panel joint)
    between them.
  - TowerBand giwa bands, 1.5 high and 0.75 proud, sit at 24, 48 and 67 (the thread's landings), each with a 0.25
    TowerAccentMetal lip on its top edge, like the tower's roof stones.
  - A steady cyan line runs up the middle of each chamfer face, broken at the bands.
  - The thread's treads and landings are built into it: their inner ends sit in the needle's face. The needle's corner
    chamfers stand back from the thread's inner line (|x| or |y| 36) by up to 10.8, leaving a triangular pocket (legs
    10.8) at each corner. So every tread or landing that passes a chamfer runs on to meet the chamfer face (up to 10.8
    longer at the corner), and the pocket below it is filled with TowerStone from the floor to the stair's surface. No
    gap and no unguarded drop is left anywhere along the inner edge. The cyan chamfer lines break where a tread or
    landing meets them.
- **The fins become the arms.** Outside, each fin is solid stone on a face's middle. Inside, its axis is a nave, and the
  fin's mass stands at the nave's end, in TowerFin limestone:
  - the east fin's root is the welcome wall;
  - the north and south fins' roots are the end walls at y ±196;
  - the drum-side fin (from 67 up) stands over the passage and the joint block.
  The plan is the fins' cross carved as void; the elevation outside is the fins as solid.
- **The nave piers:**
  - 28 wide by 12 deep on each pier line, at \|axis\| 126 to 154 and 168 to 196: two per side, sixteen in all.
  - TowerStone, with a TowerPlinth plinth course 1.4 high projecting 2 (a sitting ledge along each pier's nave face),
    TowerJoint joints at 40 and 80, and TowerBronze arrises.
  - Each has a lit display case let into its nave face: 8 wide, 12 tall (z 6 to 18), 1.5 deep, P:Glass front, a single
    object on a TowerPlinth shelf (a celadon vessel in the east and north arms; a bronze model of the stadium's rig node
    in the west and south arms).
  - Each pier carries a bracket set (gongpo) of TowerStone blocks and TowerBronze arms: three stepped tiers by the kit's
    `BRACKET_TIERS` 3, `BRACKET_STEP` 4 and `BRACKET_TIER_H` 6, so 18 high, under the beam. There is no oak.
- **The nave beams.** Each pier pair carries a TowerBand beam 28 wide and 12 deep across the nave's 144 between pier
  backs: 52 to 64, or 88 to 100 in the east nave. The span is 12 to 1, with the bracket sets taking the bearing. The
  nave's ceiling is these beams, with glowing panels in the bays between them, so the pier and slot rhythm runs
  overhead too.
- **The crossing piers.** The crossing's four chamfer faces are the faces of triangular stone masses filling its corners
  (40 on their short sides, which face the aisles' and niches' ends).
  - TowerStone, rising 0 to 100 and carrying the crossing's coffered ceiling.
  - Each has a lit slot 14 by 80 (z 10 to 90) and two bracket sets under the ceiling (82 to 100), at the face's quarter
    points, either side of the slot (and of the north-east pier's door, whose head at 81 they clear by 1).
  - The north-east pier's slot runs 10 to 60 (14 by 50), its door and landing at 67.
- **The lantern's beams.** Over the north, south and west mouths of the crossing, a TowerBand transfer beam 12 deep
  (52 to 64) and 12 thick (\|axis\| 100 to 112) spans the mouth. It is 168 long (±84 across), so each end bears 12 into a
  crossing pier's mass where the octagon's chamfer face meets the beam's line. The lantern screen stands on it
  (64 to 100).
- **The portal megacolumns** stand in the passage, outside the lining, as unclad steel, as the rig built them.
  - Every lobby part keeps 0.1 (`COLUMN_GAP`) off them. Their foot zones stand in holes in the passage floor, by the old
    `column_holes` rule.
  - The passage's soffit glow runs between them, and the threshold's floor joints stop on each foot.
  - Above 67 they are the drum-side fin's (b3), not the lobby's.
- **What carries what:**
  - The 64 to 67 slab bears on the nave beams and the quadrants' faces.
  - The 27 to 30 soffit slab bears on the pier lines, the linings and the closed mass above it.
  - The 67 platform cantilevers 12 from the needle.
  - The bridge spans 69.2 on its girder, from the needle's landing to the crossing pier.
  - The gallery and corridor stand on closed mass.
  - Nothing hangs free.

## 6. Zones and furniture

The house rules hold throughout:
- seating floats with space behind it;
- only shelves, cabinets and ledges stand against walls;
- nothing stands on a route;
- players may climb anything.

### The pieces

| Piece | Make-up | Footprint |
|---|---|---|
| Lounge group | two 3-seat sofas (8.4 by 3, P:CharcoalWool on TowerBronze plinths) facing across a TowerPlinth low table (8 by 3.6, 1.4 high, TowerBronze base), and an armchair (3 by 3) at each end | 16 (along the space) by 11.2 |
| Stone bench | TowerPlinth, 12 by 3 by 1.4, a TowerBronze base reveal, 4 seats | 12 by 3 |
| Tree | a TowerPlinth planter 4.8 square by 2.4 (`PLANTER`) holding a Korean pine about 20 tall: a tapered trunk in three pieces, eight branch arms and tiered foliage pads (P:Bark, a living tree, not timber; P:Foliage); about 30 parts | 4.8 square |
| Cabinet | TowerStone, 60 long, 2 deep, 1.4 high, TowerBronze top edge, against an aisle's back wall, with three celadon vases (P:Celadon) | 60 by 2 |

### The zones

**The narthex, arrival** (x 196 to 255, y -112 to +112):
- the concierge, the welcome wall, the twin niche and the trees, as in section 3;
- a lounge group at (230, -90), spanning x 222 to 238, clear of the turning route and 17 from the wall;
- a stone bench facing the welcome wall (x 232 to 235, y -6 to +6), 20 from the wall and 10 clear of the turning route;
- the door band (y 85 to 99) clear to the aisle;
- the turning route (x 196 to 222) clear to the nave;
- the group 17 from the wall and 16 from the tree.

**The north-east aisle, the arrival gallery** (y 72 to 112, x 112 to 196):
- the route band y 84 to 100 kept clear. With question 1's portal, the band through the narthex widens to y 85 to 107,
  and in the aisle it stays 16;
- two stone benches on the pier side facing the route (x 134 to 146 and 176 to 188, y 78 to 81), clear of the slots;
- a cabinet on the back wall (x 124 to 184);
- the lit end panel on the crossing pier;
- 6 behind each bench to the pier backs, and 10 between the route and the cabinet.

**The south-east aisle, the lounge** (y -72 to -112, x 112 to 196):
- two lounge groups at (133, -92) and (175, -92), with a tree at (154, -92) between them;
- a cabinet on the back wall (x 124 to 184);
- 12.4 behind each group to the cabinet and 14.4 to the pier line; 10.6 either side of the tree.

**The east nave, the processional** (x 112 to 196):
- the floor kept clear, except the inlays: the axis line and a TowerBronze bay line across the nave at each pier pair;
- the pier plinth ledges and lit cases along both sides;
- 120 clear between the piers, 116 between the plinths.

**The crossing, the needle court** (the octagon):
- the needle, the thread and the queue zone;
- four stone benches, one before each crossing pier's chamfer face, parallel to it, their backs 12 off it, facing the
  needle;
- **the compass:** two TowerBronze inlays, the crossing's own octagon traced 1 inside its edge, and a second octagon
  ring at ±61 (12 outside the stair's guard, its corners cut at 45 degrees like the needle's), and on
  each axis at the ring a bronze arrow inlay pointing down its arm, with a floor plate naming where it leads;
- 63 clear between the stair's guard and the main faces, and 45.8 between it and each bench.

**The west nave, the stadium approach** (x -196 to -112):
- as the east nave: the inlays, ledges and cases;
- the axis line on to the passage;
- 120 clear between the piers, 116 between the plinths.

**The west aisles, the event lounges** (y ±72 to ±112, x -196 to -112):
- each with two lounge groups at x -133 and -175, a tree at x -154 and a cabinet;
- the same clearances as the south-east aisle.

**The threshold, before the stadium** (x -255 to -196):
- two event boards: TowerStone monoliths 6 (along y) by 2 by 24 tall, at x -230, y 93 to 99 and -93 to -99, each with a
  screen face toward the nave reading 한마당 CONVERGENCE;
- a stone bench each side (x -216 to -204, y ±90.5 to ±93.5) facing the axis, 18.5 clear behind;
- a tree in each west corner at (-245, ±100);
- the passage's 147 width open, with every piece outside it.

**The north arm, the water garden** (nave x ±60, y 112 to 196):
- **the ink-stone pool:**
  - a TowerStone basin 12 by 48 (x -6 to +6, y 130 to 178), 1.4 high;
  - water (P:Water) at 1.2;
  - a NEEDLE accent-metal coping, and a TowerGlow line under the coping;
- three trees each side, at x ±30 and y 136, 154 and 172;
- a stone bench each side facing the water (x ±16 to ±19, y 148 to 160);
- clearances: 10 between the pool and each bench; 8.6 behind each bench; 27.6 between each tree planter and the pier
  faces.

**The north arm's niches** (y 112 to 126 and 154 to 168, both sides; recessed from \|x\| 72 to 84):
- a stone sitting ledge (14 by 3 by 1.4);
- a lit lattice 14 by 60 (z 4 to 64) behind it;
- four niches.

**The south arm, the gallery** (nave x ±60, y -112 to -196):
- **the NEEDLE model** on the axis:
  - a TowerPlinth plinth 16 square by 1.4 (x -8 to +8, y -142 to -158) with a TowerBronze edge;
  - on it the tower at 1:100, 33.3 tall: the shaft, the four fins, the roof stones, the crown and finial, the cyan
    chamfer lines and a red seal.
- **the below-street stair** (answer 100), east of the axis:
  - its cut 22 by 31 (x +24 to +46, y -165 to -196) behind the house guard;
  - the open end at y -165, so one walks off the top flight north, toward the crossing.
- **the service lift** (answer 100), behind the west pier line:
  - its shaft 20 by 15 (x -92 to -72, y -153.5 to -168.5);
  - its door 8 wide facing +x, in the west slot at y -154 to -168;
  - its 12-deep landing is that slot (x -72 to -60), kept clear;
  - its walls rise from the floor to 64, under the nave's slab, and the quadrant's mass round and above it stays closed.
- clearances: 15 between the plinth and the stair's guard (x 8 to 23), and 52 west of the plinth to the pier faces
  (x -8 to -60). The axis is clear from the crossing to the plinth and from the plinth to the end wall; the plinth
  itself sits on it.

**The south arm's niches** (y -112 to -126 west, and y -112 to -126 and -154 to -168 east):
- as the north's;
- three niches.

**The north and south end walls** (y ±196):
- TowerFin limestone;
- three lit lattice windows 14 by 56 (z 4 to 60) on the slot module: piers of 23, 28, 28 and 23 between them, across
  the 144;
- a stone ledge 1.4 high along the wall. In the south wall, the ledge stops at the below-street stair's guard
  (x 23). The east window (x 35 to 49) rises over the stair's well, its sill at 4 above the 3.5 guard.

**The 67 level** (the platform, bridge, pier landing, gallery and corridor), as section 4.

### Floor and wall pattern, so no surface is bare

- **Floors:** TowerPlinth throughout, with TowerJoint joints flush on a 42 grid aligned to the pier rhythm (along and
  across every space), and the TowerBronze inlays named above.
- **Walls** (the aisles' back walls, the narthex's and threshold's walls, the quadrants' faces):
  - TowerPlinth panels with TowerStone pilasters 6 wide and 1 proud every 42;
  - TowerJoint vertical joints midway between the pilasters;
  - the 27 to 30 soffit edge in TowerBand.

### Features and art

- **Water and light:** the ink-stone pool, the eye's screen, the lantern, the crossing piers' slots, the welcome wall,
  the thread's warm line.
- **Art:** the NEEDLE model, the great seal, the lit pier cases, the celadon on the cabinets.

## 7. Materials, colour and light

**The intent:**
- **cold cyan** marks NEEDLE's edges: the needle's chamfers and the model's;
- **the warm hanji glow** marks where people are: the lattice, the thread, the coves, the eye;
- **red** is the name, and only as seals;
- **pale stone** is the mass: warm grey-white granite piers and needle, a shade deeper marble floors and walls, lighter
  limestone at the fins' roots (palace platforms, fortress walls, stone pagodas);
- **dark giwa metal** is overhead: every ceiling, beam, coffer and soffit, as the tower's eaves and roof stones are;
- Blade Runner 2049 is the boldness and the night: by night the stone goes dim and the hanji screens, the cyan edges and
  the red seals carry the look, as brief 60's "Future Korean first" sets for the tower.

There is no oak or walnut. The only P:Bark is living pines.

Every Kit.SeoulTowers.Finish entry below must exist (b2's kit) before the lobby builds.

| Surface | Finish (brief 60's layered palette, "Future Korean first" values) |
|---|---|
| Floors, lining walls, the narthex's and threshold's walls, plinths, ledges, benches, desk, planters, the bridge deck | TowerPlinth (pale Marble 196,190,178, reflectance 0.05): the base's finish, since the lobby is the base from 0 to 67 |
| The needle, nave piers, crossing piers, pilasters, linings of the eye and passage | TowerStone (Granite, warm grey-white 214,208,196: the main piers' finish) |
| The welcome wall and the end walls (the fins' roots) | TowerFin (Limestone 226,220,208, lighter and smoother) |
| Nave beams, transfer beams, the 27 to 30 soffit edge, the canopy fascia, the bridge girder, the thread's stringer, the needle's bands; every public ceiling, coffer and soffit (the naves' bay panels' frames, the crossing's coffers, the aisles', narthex's and threshold's soffits, the lift hall's ceiling, the undersides of the stair, bridge and slabs) | TowerBand (dark giwa gunmetal 46,48,54): giwa overhead |
| Bracket arms, lattice frames (`FRAME_W` 1.5), floor inlays, furniture bases | TowerBronze |
| The bands' lips, the eye's edge, the seals' frames, the pool's coping, the axis line | NEEDLE's TowerAccentMetal (dark bronze 110,78,46) |
| Service faces only (the service shaft, the below-street stair's well walls) | TowerSoffit (Concrete 170,168,162) |
| Joints | TowerJoint (SmoothPlastic 150,145,135; 0.4 by 0.3) |
| Lattice screens (slots, lantern, eye, crossing piers, niches, end walls, welcome wall, panels) | the kit's ajasal before a TowerGlow panel, steady (not switched with the city's night) |
| Cyan | the needle's four chamfer lines, 0 to 100, steady, not show runs (so no movement-data change); the model's |
| Seals | TowerSeal blocks with TowerWhite strokes, reading left to right: the great seal (24 square), by the kit's `seal` at its size if it scales, else the same construction |
| Guards | the house guard |
| Doors | the house glass leaves |
| Upholstery | P:CharcoalWool: dark seats on pale floors, as giwa over pale stone |

**Light:**
- The crossing is lit by the lantern and the crossing piers' slots.
- The naves are lit by their slot screens, the beams' glowing bay panels (TowerGlow behind TowerBronze ribs every 12)
  and the pier cases.
- The low spaces get the house downlight on a 24 grid, and the house cove along each aisle's pier side and the
  narthex's and threshold's soffit edges.
- The lift hall keeps the module's LiftDoorSpots.
- The thread is a TowerGlow line on its outer stringer from the floor to 67, continuing under the bridge's edges.
- The pool gets the glow line under its coping, reflected in the water.
- The crossing's ceiling at 100 is dark TowerBand coffers on a 24 grid of TowerBand beams (giwa overhead, the hanji
  glowing in it), a TowerGlow panel in each coffer,
  and the 2-wide TowerGlow ring round the needle.
- Everything inside is steady, day and night.

## 8. Signage and wayfinding

Signs are bilingual plates, as the house makes them: Korean then English, in the house sign finishes and LabelFont.
Carved names are inset strokes. There is no middle dot anywhere, and no other house name is used.

| Where | Text | Form |
|---|---|---|
| Canopy fascia, outside | 바늘 NEEDLE | carved, 2 tall |
| Welcome wall | 바늘 NEEDLE | plates 4 tall, z 21 to 25 |
| Concierge desk | 안내 INFORMATION | plate |
| Inside over the street door | 출구 EXIT | plate, beside the house exit sign |
| Over the eye | 승강기 LIFT | carved, 4 tall, z 54 to 58 |
| In the hall | L 로비 LOBBY, 5층 테라스 TERRACE, 200층 전망대 SKY DECK | the lift module's directory and displays |
| The thread's foot (south-east corner) | 계단 STAIRS, 5층 테라스 TERRACE | plate on a TowerBronze post 1 square and 6 tall at (54, -54), diagonally off the foot square's outer corner (a 1-square post, walked round on both sides), clear of the queue zone and the stair's approach |
| The compass plates (crossing ring) | east 출구 EXIT; west 한마당 CONVERGENCE; north 정원 GARDEN; south 전시 GALLERY | floor plates |
| The pier door at 67 | 테라스 TERRACE | plate |
| Inside over the terrace door | 테라스 TERRACE | plate |
| Over the passage, lobby side | 한마당 CONVERGENCE, 콘코스 CONCOURSE | plates on the joint block's face |
| Over the passage, concourse side | 바늘 NEEDLE, 로비 LOBBY | plates |
| The below-street stair's guard | 계단 STAIRS, 서비스층 SERVICE | plate |
| The service lift door | 서비스 승강기 SERVICE LIFT | plate |
| The model's plinth | 바늘 NEEDLE 1:100 | plate |
| Event boards | 한마당 CONVERGENCE | the board's screen |

**Wayfinding beyond signs:**
- The accent-metal axis line runs from the narthex to the eye, and on through the west nave to the passage.
- The thread is visible from every arm's mouth.
- The compass arrows point down each arm.

## 9. Walkability

House widths: primary 12, aisle 6. House head: the door's 10. An avatar is 5.5.

| Route | Clear width | Clear height |
|---|---|---|
| Street door | 14 (22 with question 1) | 10.5 (26.67) |
| Door band through the narthex and the north-east aisle | 14 (the aisle's route band 16) | 27 |
| Narthex, the turn to the nave | 26 (x 196 to 222) | 27 |
| East nave | 120 (116 at the plinths) | 88 under the beams, 100 between them |
| Crossing round the stair | 63 on the main axes; 45.8 to the pier benches at the corners | 100 |
| Eye and lift hall | 26 | 14 at the doors, 52 in the eye |
| Queue zone | 24 by 26, kept clear | 100 |
| **The thread** | 12 flights; 12 by 12 corner landings | open to 100 over every tread (no flight stands above another) |

**The thread in detail:**
- The flights:
  - flight 1 on the south side, heading west, 24 risers, z 0 to 24;
  - flight 2 on the west side, heading north, 24 risers, z 24 to 48;
  - flight 3 on the north side, heading east, 19 risers, z 48 to 67.
- Riser positions, each riser 1 and each tread 3:
  - flight 1: risers at x +36, +33 down to -33; the 24th lifts onto the z 24 level, which runs from x -33 into the
    south-west landing;
  - flight 2: risers at y -36 up to +33; the level at 48 runs from y +33 into the north-west landing;
  - flight 3: risers at x -36 up to +18; the level at 67 runs from x +18 (18 to the north-east corner square at 36).
- Each flight's 23 or 18 treads lie between its first and last riser; each top level joins its landing.
- That makes 67 risers on 64 treads.
- **The foot.** The south-east corner square (x 36 to 48, y -36 to -48) is floor at z 0, open on its east edge (x 48)
  and its south edge (y -48). One steps onto the first riser at x 36 from it. The sign post at (54, -54) stands off the
  square's outer corner, in front of neither open edge, and the queue zone (y -13 and north) is 23 clear of it.
- The first 11 risers of flight 1 (from x +36, their treads ending at x +3) sit on a solid TowerPlinth base, so no one walks under a soffit lower
  than 10. Beyond them the flight's underside clears 10.5 to 22.5 over a walkable strip.
- Guards: the house guard on the thread's outer edge (x or y 48) from the first riser up, and on the platform's open
  edges. The foot square at z 0 needs none. The inner
  edge is the needle's face everywhere, its corner chamfers met by lengthened treads and filled pockets (section 5).

| Route | Clear width | Clear height |
|---|---|---|
| Platform | 12 | 33 |
| Bridge | 12 between the guards (deck 14) | 33 |
| Pier door, pier landing | 12 by 14; the room's route 12 from door to exit, with a 45-degree turn | 14 |
| Terrace gallery | 25 clear of the ledges | 33 |
| Corridor | 14 | 14 |
| Terrace door | 14 | 10.5 |
| Aisles, from the naves | 14 per slot; aisle groups with 12.4 or more behind | 27 |
| West nave to threshold | 120 | 52 under the beams |
| Threshold | 59 deep; 147 at the passage | 27 |
| Passage | central way 82.8 at the feet (86.8 above 5.1); side ways 14.1 at the feet (16 above) | 26.67 |
| Exits 12 and 1 | their own 16.7 | their own heads |
| North arm | two ways of 27.6 outside the trees; 10 between the pool and the benches | 52 under the beams |
| South arm | the axis, 15 or more between the model and the stair's guard; the service landing 12 deep | 52 under the beams |

**Guards** (the house guard, 3.5):
- the thread's outer edge;
- the platform;
- the bridge;
- the gallery's two slots;
- the below-street stair's three closed sides.

No prop stands on any route above. Every piece of furniture, planting, plinth and board stands outside the widths given.

## 10. Part estimate

Lattice bars are counted with the kit's own ajasal rule (cell 12, bar 1.2):
- 14 × 34: 28 bars;
- 14 × 60: 46;
- 14 × 33: 28;
- 144 × 36: 230;
- 14 × 80: 64;
- 14 × 50: 38;
- 26 × 38: 46;
- 120 × 16: 92;
- 14 × 56: 46;
- 14 × 24: 20;
- 14 × 20: 12;
- 56 × 10: 36;
- 14 × 10: 10.

Each screen adds its frame (4) and its glow panel (1 to 3).

| Element | Parts |
|---|---|
| Shell: floors, joints and inlays (80); walls with pilasters and joints (135); ceilings: bay panels, coffers, soffits, coves, downlights (310) | 525 |
| Nave piers (16, with plinths, joints, cases and bracket sets: 290), beams (8 × 4), the eight east and west slots' screens and lintels (280), the east nave's 67 to 100 slots (76), seven niches (390), soffit lines | 1,075 |
| Crossing: four crossing piers with slots and bracket sets (340), three transfer beams (12), three lantern screens (725), the compass (20), four benches (28) | 1,125 |
| The needle: courses and joints, bands, cyan lines, the eye and its screen, the upper eye, the ring; the two lift landings re-clad (120) | 300 |
| The thread: 64 treads, landings, stringers, the warm line, guards, the base | 120 |
| Platform edge, bridge, pier landing, gallery, corridor and its lattice band, terrace door | 90 |
| Entrances: street door and canopy, twin niche, passage | 55 |
| Concierge, welcome wall, the north-east aisle's end panel | 140 |
| Furniture: 7 lounge groups, 11 benches, 4 cabinets with celadon | 295 |
| Planting and the pool: 13 pines at about 30 parts, the basin | 400 |
| The model and the event boards | 95 |
| Signs | 55 |
| Below-street heads: the guard, the service shaft and door | 25 |
| Trim | 60 |
| Contingency (10%) | 435 |
| **Total** | **about 4,800** |

That is about a quarter of NEEDLE's skin (about 20,000) and about 5% of brief 60's 100,000 spare.

**What to cut first, in order** (the lantern last, since it is the vertical climax):
1. The niches' lattices to their upper half, 14 × 30 (about 160).
2. The pines to about 15 parts each (about 200).
3. The downlights to a 36 grid (about 60).
4. The model to its shaft, fins and crown (about 40).
5. The nave piers' bracket sets (about 130).
6. Only then the lantern screens (about 700), with plain TowerStone panels and three glow slots standing in (about 30).

**The minimum build** (about 3,400 with its contingency). Below it the lobby is the empty floor again, so it is never
cut:
- the needle with its eye and courses;
- the thread with its landings and guards;
- the sixteen nave piers with their cases, slot screens and beams;
- the four crossing piers;
- the concierge and welcome wall;
- the seven lounge groups and the benches;
- the pool and its trees;
- the model;
- the event boards;
- the floor and wall pattern;
- the signs;
- the 67 route to the terrace.

## 11. Questions for the user

1. **May NEEDLE's one street door become a portal, 22 wide by 26.67 tall, at y +85 to +107?** Recommended: yes. Its
   head then sits on the passage's head line and under the canopy and the collar's white band, so both ways in share one
   height. Today's 14 by 10.5 reads as a side door under a 67-tall collar. It changes only NEEDLE's `DoorSize` and its
   `door_cut`.
2. **What colour is the thread's line?** Recommended: the warm hanji white, keeping red for seals only, as you said.
   The alternative is the seal red as 홍실, the red thread, which would make the thread the lobby's one red line outside
   a seal.

## For the director (not the user's questions)

- **Giwa overhead.** Every public ceiling, coffer and soffit is TowerBand, the dark giwa metal, as your message asked
  ("dark metal ceilings or coffers like giwa"). Brief 60 lists TowerSoffit for undersides, so this is your call to
  confirm. TowerSoffit stays on service faces.
- **The thread replaces the old terrace stair.** It replaces `seoul_towers_terrace_stair`'s two flights through a ceiling
  well. Answer 97 is kept: the thread is answer 97's open stair, from the lobby, shared with the concourse, to the terrace
  door. The checks that look for the old stair check the thread instead. The lift is the
  quick way to the terrace. The thread, bridge and gallery are the long way, about 260 from the stair's top to the door.
  The crowd at the terrace stop stands in the upper eye's 24-deep reveal, so the 12-wide platform only carries the walk. The terrace stop is never a dead end: the lift and the thread both leave
  it.
- **The pines are P:Bark,** living trees, not timber, under the no-wood rule. Name it to the user if you think they'll
  object.

- **The crossing and the east nave rise to 100,** past the 0 to 67 frame in my brief. The terrace stop in the needle
  needs open air at 67, and the volume is interior.
  - If you hold the lobby to 67:
    - those ceilings drop to 64;
    - the lantern and the east nave's upper slots go;
    - the top 13 risers of the thread rise through a guarded ceiling well (x -21 to +48, y +36 to +48);
    - the platform, bridge and pier landing become an enclosed passage 14 tall on the same plan;
    - the gallery becomes the corridor's continuation.
  - That is about 750 parts fewer, and a weaker lobby.
- **The lift hall's walnut** needs `seoul_towers_lift`'s cladding to take a finish set, once for all three towers
  (section 4 has the lobby-side stopgap).
- **The layered palette's Kit entries,** including NEEDLE's TowerAccentMetal, come from b2's kit before the lobby builds.
- **The megacolumns' x and the tower's centre** are to confirm at placement (`seoul_towerkit_form.place` is not
  implemented).
- **The terrace door at 67** (y +85 to +99) is a skin cut and the terrace's door record. The terrace's owner keeps the
  ledge's planters and benches clear of it.
- **The below-street heads** move from the old arrival zone to the south arm (section 6). b2's Below fits under the new
  rects.

## Judge notes

**The first judge** (Sonnet) scored detail 8, architectural sense 7, fit 9, language and palette 7, walkability 7 and
budget 8, with ten must-fix items.

**Followed:**
- The layered palette (remapped by surface; brief 60 gained it after the draft was written). Since then the
  director relayed the user's "Future Korean first" values (pale granite and marble, limestone fins, dark giwa metal
  overhead), and section 7 follows them: the same finish names, pale halls, dark metal ceilings, hanji light.
- The blocked door sightline (the north-east aisle is now the arrival gallery with a clear band and a lit end panel).
- The 1-stud gap (the thread and platform are now 36 to 48, built into the needle).
- The bridge's end and the eye's deck (the corner cut on x + y = 87.5; one deck; the bridge corrected to 68.2 long).
- The pier landing (4-thick walls, a stated exit, no bench).
- The beam levels (12 deep: 52 to 64, 88 to 100).
- The canopy (springing from the collar's face, y 85 to 115, at 27 to 30).
- The closed volumes and supports (section 2).
- Deciding the 100 ceiling in the document and dropping the user question. The fallback stays only as a short note for
  the director, because the 0 to 67 frame came from the director's brief, not the user.

**Should-fix items, all taken:**
- the thread's count (64 treads; three corner landings plus the top run and platform);
- deeper beams;
- the staff spot;
- the welcome wall's plates;
- the twin niche's depth;
- detailed pines;
- the lift-cladding stopgap;
- the LIFT carving's size.

**Empty-floor risks addressed:**
- pier ledges and lit cases along the naves;
- the compass and the pier benches in the crossing;
- a floor joint grid and wall pilasters everywhere;
- the corridor's lattice band;
- every niche and slot listed by position.

**Not followed, or corrected:**
- **The public floor area.** The judge put it at about 127,000. Counting the naves between pier faces (40,300, as the
  judge said) and adding the slots and niches open to the floor (about 4,000) gives about 131,000 (45%). The draft's
  135,000 counted the piers as floor.
- **The drum opening.** The judge could not check its width. 147 follows from the joint module's own rule for the
  half-angle (15 degrees plus (2.5 + 0.3) / 74.6 radians at the glazing radius, 248.7 studs).

**The second judge** (Sonnet) scored detail 9, architectural sense 8, fit 9, language and palette 8, walkability 7 and
budget 8, with five must-fix items. It judged the palette against the "Future Korean first" values.

**Followed:**
- The desk seal (dropped: it couldn't fit the 3.6-tall front, and the great seal stays).
- The chamfer pockets beside the thread (treads and landings meet the chamfers, the pockets are filled).
- The narthex group's overlap with the turning route (moved to x 230).
- The stair sign's position (54, -54).
- The fifth item was already resolved: the only TowerSoffit left is the service faces.

**Should-fix items taken:**
- the giwa-ceiling choice, the thread replacing the old terrace stair, the long terrace route and the pines' bark, all
  flagged for the director;
- the cut order, with the lantern now last;
- a bench facing the welcome wall, so the narthex's middle isn't bare.

**Not taken:**
- **The platform stays 12** (the house primary width). The lift's crowd stands in the upper eye's 24-deep reveal, not
  on the platform.
- **The street portal stays a user question.** It changes NEEDLE's `door_cut`, which is the user's to approve. The
  14-wide door still works if the answer is no.
- **These notes stay in the file.** They are the record this process asks for, not current-state text.

**The final judge** (Sonnet) scored detail 9, architectural sense 8, fit 9, language and palette 9, walkability 7 and
budget 9, and gave the verdict revise. It had two must-fix items, both now fixed in this file (after that judge, not
re-judged):
- the great seal stood behind the last east nave beam, so it moves to z 60 to 84;
- the thread's foot had no stated open edge, so the foot square is now open on its east and south edges.

**Should-fix items now fixed in this file, also after that judge:**
- the transfer beams bear 12 into the crossing piers;
- the compass is two named inlays;
- the naves are 116 clear at the plinths;
- the bridge's deck is 14 (12 clear), so the corner cut is on x + y = 86.1 and the bridge is 69.2 long, superseding the
  68.2 above;
- the base's risers are stated exactly;
- the north-east pier's bracket sets are placed;
- the thread is named as answer 97's stair;
- the terrace stop has two ways out;
- the portal's width is stated against `door_cut`.

**Not changed:**
- The judge's 64 between the stair and the crossing faces ignores the guard's 1-wide shoe (112 less 49 is 63).
- Its "about 47" to the benches measures from x 48, not the guard's outer face. Both of the document's figures stand.

**The confirming judge** (Sonnet, run at the director's request) scored detail 9, architectural sense 9, fit 9,
language and palette 9, walkability 7 and budget 9, and gave the verdict revise. Its one must-fix was the pier
landing's exit, not 12 clear; the exit moves to y 88 to 100. Its walkability should-fix items were also fixed once,
after it, and not re-judged:
- the south arm's axis wording, and the ledge and window over the stair's well;
- the narthex group's 17;
- exact riser positions;
- the service shaft's height;
- the sign post and the desk's 2 setback;
- the portal's door band.
The answer 97 change stays a director's flag.

