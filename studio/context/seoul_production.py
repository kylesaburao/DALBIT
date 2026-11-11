#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the production section of SeoulPlan, s3's.

The eight compounds and their pylons, the overhead rig, every fixture with its stable id, the sound points and the
crowd and DJ spots, in plan studs. The contract is docs/detail-notes/seoul/production.md; the archive
(docs/detail-notes/seoul/archive/geometry/chunks: production, rigging, experience, stage, basement) is authoritative
for construction, read as data through s1's ctx.

API (s1's seoul_plan.py loads this file with runpy and calls these with its ctx):
    section(ctx) -> dict            the Production table: the data below, Show, and every part row (seoul_rows'
                                    encoded keys, from seoul_production_rows.py); the fixture rows and LED strip runs
                                    from seoul_production_fixturelist.py, the sound points, spots, sensors, monitors
                                    and Detail from seoul_production_spots.py
    checks(ctx, tables) -> list     (passed, message) pairs, from seoul_production_checks.py
    client(ctx, tables) -> dict     SeoulShowPlan.Production, from seoul_production_client.py
    riser_boxes(ctx) -> list        the eight service riser boxes, each square to its compound (s2 cuts its slab at
                                    each box as it stands, turned to its Yaw)
    rig_envelopes(ctx) -> list      the rig's clearance boxes (s4 keeps its towers out of them; answer 90), Exposed on
                                    the exposed members'
    spine_lines(ctx) -> list        the roof's three spines over the rig: the trusses trimmed to their seats on the
                                    towers' shoes (answers 120, 123, 127, 139), for the roof to clad

ctx gives role(name) (archive objects with that role), xy(x_m, y_m) and z(m) (plan studs), studs(m), yaw(deg) (an
archive angle to a plan yaw, Kit.yaw's convention), beam(obj) and box(obj). Only _beam and _box know the shape
those two return, and only _stadium knows how the Stadium table is reached.

Shapes: a point is (x, y, z) in plan studs, z above the street; a size is (x, y, z) in studs in the piece's own
axes, x along its Yaw; a beam is {Id, A, B, W, H}; a box is {Id, C, S, Yaw}. Fixture rows carry their Position and
Size as {x, y, z} (the manifest's PlanVec), and so does every point of the client table. Every yaw is a plan yaw in
degrees. No field is ever None (the core's writer takes none): rows in one list share one shape, with the NO_*
sentinels.
Angles named azimuth without "plan" are the archive's (degrees counter-clockwise from archive +x about the stage
centre); the client's Azimuth is the plan angle.
"""
import math
import re
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")  # by path, as seoul_plan.py loads it
SHOW_RUNS = runpy.run_path(str(HERE / "seoul_show_runs.py"), run_name="notmain")  # the venue's run contract
KIT_LUAU = HERE.parent / "build" / "Kit.luau"
PRECISION = 3  # decimals kept on every stud value: a thousandth of a stud
POST_TOL = 1e-3   # metres: two fence panel ends this close share one post
FIT_TOL = 1e-3    # a length (studs, or metres in the archive frame) a corner may pass a face and still fit
ANGLE_TOL = 1e-6  # degrees: an angle this close to a boundary lies on it


class Role:
    """The archive's role names this section reads."""
    PAD = "independent_foundation"
    PLINTH = "compound_plinth"
    FENCE = "fence_panel"
    COLUMN = "pylon_column"
    HORIZONTAL = "pylon_horizontal"
    DIAGONAL = "pylon_diagonal"
    CAP = "pylon_cap"
    STILE = "ladder_stile"
    RUNG = "ladder_rung"
    PLATFORM = "service_platform"
    GUARD = "safety_guard"
    TRAY = "vertical_cable_tray"
    ARRAY_HANGER = "array_hanger"
    ARRAY_SUSPENSION = "array_suspension"
    LINE_ARRAY = "line_array_module"
    PYLON_HEAD = "moving_head"
    PYLON_LASER = "laser_projector"
    DISTRIBUTION = "distribution_cabinet"
    NETWORK = "network_cabinet"
    HAZE = "haze_cabinet"
    FOOTING = "portal_footing"
    MEGACOLUMN = "portal_column"
    COLLECTOR = "portal_collecting_beam"
    CHORD = "radial_truss_chord"
    VERTICAL = "radial_truss_vertical"
    TRUSS_DIAGONAL = "radial_truss_diagonal"
    PRIMARY_HANGER = "primary_hanger"
    PRODUCTION_RING = "production_annulus"
    SECONDARY_RING = "secondary_annulus"
    TERTIARY_RING = "tertiary_annulus"
    CROSS = "cross_member"
    RING_HEAD = "ring_moving_light"
    LED_BAR = "led_bar"
    RING_LASER = "ring_laser"
    PA_CARRIER = "central_pa_carrier"
    PA_HANGER = "central_pa_hanger"
    PA_MODULE = "main_array_module"
    DJ = "dj_location"
    SENSOR = "rig_sensor"
    MONITOR = "perimeter_monitor"
    STAGE = "stage_base"
    COUNTER = "dj_counter"
    REVEAL = "lighting_reveal"
    SHAFT = "production_shaft"
    CABLE_ROUTE = "buried_cable_route"


# The archive's box size is (x, y, z) in the box's own axes (scene.json's geometry_type_contract), and every box role
# here keeps that order except the two sized from scene.json's constants.compound_size_m: the compound plinth and its
# founded pad (the plinth's size plus 1.5 m each way). Their size reads (along y, along x, z). The evidence is each
# compound's five fence panels, beams with exact end points: they run 9.6 m along the plinth's own x (+-4.8 m) and 8 m
# along its y (+-4.0 m), identically in all eight compounds. Read in the contract's order the plinth (+-4 by +-5 m)
# leaves the fence's ends 0.8 m past its x edges; read swapped it holds the fence (the long sides on its y edges, the
# short sides 0.2 m inside its x edges) and the pad keeps an even 0.75 m round the plinth. The other box roles fit
# their bounds in the contract's order (the fences, columns, horizontals, guards and ladder), and line_array_module
# turns rotation + 90 to set its tangential width, the contract's convention.
SIZE_YX_ROLES = frozenset((Role.PAD, Role.PLINTH))

PRODUCTION_ROLES = (Role.PAD, Role.PLINTH, Role.FENCE, Role.COLUMN, Role.HORIZONTAL, Role.DIAGONAL, Role.CAP,
                    Role.STILE, Role.RUNG, Role.PLATFORM, Role.GUARD, Role.TRAY, Role.ARRAY_HANGER,
                    Role.ARRAY_SUSPENSION, Role.LINE_ARRAY, Role.PYLON_HEAD, Role.PYLON_LASER, Role.DISTRIBUTION,
                    Role.NETWORK, Role.HAZE)
RIGGING_ROLES = (Role.FOOTING, Role.MEGACOLUMN, Role.COLLECTOR, Role.CHORD, Role.VERTICAL, Role.TRUSS_DIAGONAL,
                 Role.PRIMARY_HANGER, Role.PRODUCTION_RING, Role.SECONDARY_RING, Role.TERTIARY_RING, Role.CROSS,
                 Role.RING_HEAD, Role.LED_BAR, Role.RING_LASER, Role.PA_CARRIER, Role.PA_HANGER, Role.PA_MODULE)
EXPERIENCE_ROLES = (Role.DJ, Role.SENSOR, Role.MONITOR)
RING_ROLES = (Role.PRODUCTION_RING, Role.SECONDARY_RING, Role.TERTIARY_RING)

# Every string the client compares against, written once (SeoulShowPlan.Production.Names).
FAMILY = dict(Head="Head", Laser="Laser", LedBar="LedBar", Haze="Haze", Speaker="Speaker", Wash="Wash",
              Reveal="Reveal", LedStrip="LedStrip")
GROUP = dict(Ring="ring", Pylon="pylon", Drum="drum", Platform="platform")
ZONE = dict(Floor="floor", SectorPrefix="sector.", PylonPrefix="pylon.")
NAMES = dict(Venue="hanmadang", Family=FAMILY, Group=GROUP, Zone=ZONE,
             LaserAim=dict(Out="Out", Wall="Wall", Speaker="Speaker", Down="Down"))
CABINET_KIND = {Role.DISTRIBUTION: "Distribution", Role.NETWORK: "Network", Role.HAZE: "Haze"}
FAMILY_ORDER = ("Head", "Laser", "LedBar", "Haze", "Speaker", "Wash", "Reveal", "LedStrip")
# Sentinels: rows in one list share one shape and the core's writer takes no None, so a field that doesn't apply
# holds one of these.
NO_STATION = 0      # a fixture's Station when it isn't a platform fixture (a platform reveal's is its DJ set's)
NO_PYLON = 0        # a fixture's Pylon when it isn't a pylon fixture (pylons are 1..8)
NO_SOURCE = ""      # a fixture's SourceObjectId when it has no archive object (the drum washes)
# A row's laser columns when it isn't a laser: Aim (a Names.LaserAim value), Fan and Rise (degrees), Reach (studs) and
# AimSpeaker (the aimed Speaker row's Id).
NO_LASER = dict(Aim="", Fan=0, Rise=0, Reach=0, AimSpeaker="")
SOUND_PREFIX = dict(Pylon="Pylon", Pa="Pa")  # SoundPoints names: Pylon01..Pylon08, Pa01..Pa10

# New ids (no archive object): "house.<archive group>.<role>.<nnn>", s1's form.
WASH_ID = "house.rigging.drum_wash.%03d"
REVEAL_ID = "house.stage.platform_reveal.%02d"
GATE_ID = "house.production.compound_gate.%03d"
LED_ID = SHOW_RUNS["RIG_RUN_ID"]  # an LED strip run: its fixture id, show domain id and run id
RISER_ID = "house.production.service_riser.%03d"

COMPOUND_COUNT = 8
SECTOR_COUNT = 6
WASH_COUNT = 24

# The sectors: SECTOR_COUNT equal arcs numbered clockwise from the grand entrance on the arrival axis (answers 13,
# 14: the archive's south faces the city), so their boundaries fall on the three radial trusses and their mid-lines.
ARRIVAL_AZIMUTH = 270
QUARTER_TURN = 90
LEVEL = 0  # a fixture's Tilt when it stands level (an LED strip run)

# The LED strip runs as the stadium Room module's architecture domains (b3's RoomTypes.ArchDomain), in the venue's run
# contract (seoul_show_runs.py): ShowSample counts the samples clockwise from each run's start, so u starts at the first
# sample and rises with it.
DOMAIN_PATH = SHOW_RUNS["RIG_TOPOLOGY"]           # an open arc within one sector
DOMAIN_ORIGIN = SHOW_RUNS["DOMAIN_ORIGIN"]        # u of sample 1
DOMAIN_DIRECTION = SHOW_RUNS["DOMAIN_DIRECTION"]  # u rises with the sample number

# Finishes (answer 20: existing swatches only), as s1's row prefixes: PALETTE + a Kit.Palette entry, CONTEXT + a
# Context.Finish entry, KIT + "<Kit table>.<entry>" (Kit[table].Finish[entry]). Keyed by archive material, then by the
# detail roles the constructor adds.
PALETTE = "P:"
CONTEXT = "F:"
KIT = "K:"
KIT_PALETTE_LUAU = KIT_LUAU.parent.parent / "services" / "ReplicatedStorage" / "DalbitShared" / "KitPalette.luau"
FINISH = dict(
    concrete=PALETTE + "Concrete",      # pads, plinths, footings: board-formed concrete
    structural=PALETTE + "Fin",         # pylon frames, trusses, collectors, carriers, ring hangers: dark bronze steel
    steel_light=PALETTE + "Stainless",  # caps, ladders, landings, megacolumns, the light rings, PA hangers
    fence=PALETTE + "Grate",            # fence panels and landing guards: dark metal mesh
    technical=PALETTE + "Hood",         # cabinets, cable trays, sensors, monitors: matte black enclosures
    speakers=PALETTE + "Hood",          # speaker modules: ECLIPSE's fixture black (Kit.Finish.ClubFixture)
    lighting=PALETTE + "Hood",          # heads and LED bars: the same fixture black
    laser=PALETTE + "Hood",             # laser projectors: the same fixture black
    bronze=PALETTE + "Brass",           # the DJ stand points' bronze: the house's warm metal
    # detail roles: Kit.Finish's Club keys' swatches
    fixture_body=PALETTE + "Hood",      # ClubFixture
    fixture_metal=PALETTE + "Grate",    # ClubMetal
    lens=PALETTE + "LedWhite",          # ClubLens
    cable=PALETTE + "Stainless",        # ClubCable
    # the rig's strips (answer 63): seoul_production_rig.FINISH_LIT, the always-lit Tower white on the megacolumns'
    # corners and the rings' undersides (s4's Kit.SeoulTowers.Finish.TowerWhite); seoul_production_strips.FINISH_LED,
    # the show-driven LED white strips on the rings' outer faces
    tower_white=KIT + "SeoulTowers.TowerWhite",
    led_strip=PALETTE + "LedWhite",
)

# Detail rules.
RING_SAG_SHARE = 0.1      # a ring's chord sags at most this share of the narrowest ring's radial band: reads round
CLIMB_PITCH_SHARE = 1 / 3  # ladder rungs at most a third of a standing avatar apart, so each step reaches the next
GATE_CLEARANCE = 0.1      # studs each side between the gate leaf and its posts: the leaf swings free
FLOOR_EDGE_MARGIN = 2     # studs the dance floor stops short of the drum's inside face: no one stands on the wall
MONITOR_CLEAR = 2         # studs: the side of the square kept clear round a perimeter monitor's mast

# Brief 60: NEEDLE's drum-side stone fin (b3's NEEDLE) stands between compounds 3 and 4, and their pylons' caps, brass
# and lasers reached into its two sides. Each of those compounds moves as a whole (pad, plinth, fence and gate, pylon
# with its fixtures, cabinets; its riser follows the plinth) along plan y, away from the fin, by COMPOUND_FIN_SHIFT
# studs, the director's limit, so its pylon clears the fin's side. Applied once, where the archive is read (_role).
COMPOUND_FIN_SHIFT = 5.6
COMPOUND_SHIFT_Y = {3: -COMPOUND_FIN_SHIFT, 4: COMPOUND_FIN_SHIFT}  # plan y studs by compound (tower_index)
MOVED_KEYS = ("center", "start", "end")  # the archive points a compound member's geometry holds (metres)

# s2's Stadium table: SeoulPlan.Stadium.interfaces (plan studs, radii from the stadium centre) and .entrances
# (records with a key and a kind). Until it lands on seoul, each interface value is a placeholder here in archive
# metres (s2's provisional values), which _stadium_value converts to studs.
STADIUM_KEY = "Stadium"
INTERFACES_KEY = "interfaces"
ENTRANCES_KEY = "entrances"
RECORD = dict(Key="key", Kind="kind")              # an entrance record's fields
ENTRANCE_KIND = dict(Grand="grand", Joint="joint", Exit="exit")  # its kinds (a joint: a tower joint's entrance)
STADIUM_PLACEHOLDER_M = dict(
    washR=67.0,         # the concourse roof's inner fascia: the washes' plane, the floor's edge
    washZ0=8.0,         # the washes' mount band on that fascia: its foot
    washZ1=9.0,         # and its head
    drumTop=20.1,       # the finned drum's top (answer 15)
    finR=75.6,          # the fins' outer reach
    deckOpeningR=7.0,   # the deck's centre opening (the stair's head; answers 44, 45)
)
STADIUM_HEIGHTS = ("washZ0", "washZ1", "drumTop")  # the placeholders that are heights (ctx.z); the rest are lengths
ENTRANCES_PLACEHOLDER = ("GalleryA", "GalleryB", "GalleryC", "Arrival")  # s2's grand and joint entrance keys
EXITS_PLACEHOLDER = tuple("Exit%02d" % n for n in range(1, 13))          # s2's exit keys
REVEAL_MODEL = "Reveal%02d"   # s2's reveal Models, one per DJ set by its number: the reveal rows' BindingKey
BINDING_KEY = "%s%03d"        # every other fixture's BindingKey: its family and its count in that family
# s2's inner fascia is a regular polygon with a vertex every FASCIA_FACET_DEG archive degrees from 0 (s2's 3-degree
# grid) and vertex radius washR; the washes sit mid-facet, so each mounts on its facet's plane at the apothem. The plan
# turns the archive by a quarter turn, a multiple of the step, so the vertices fall on the same multiples in plan.
FASCIA_FACET_DEG = 3
WASH_MOUNT_ID = "house.stadium.inner_fascia.001"  # the washes' Mount: s2's inner fascia, a placeholder id
# s2's podium (brief 53) through its interfaces: the DJ sets and their stands, the walk band and the side its walk
# passes, the stage's edge, the parapet's centreline and top, and each stand's approach (seoul_stadium_djsets' records,
# its field names)
PODIUM_KEYS = dict(Sets="djSets", Approach="djApproach", WalkR0="djWalkR0", WalkR1="djWalkR1", WalkVia="djWalkVia",
                   StageR="stageR", ParapetR="parapetCentreR", ParapetTop="parapetTop")
STADIUM_MODULE = "seoul_stadium"        # s2's facade: its interfaces(ctx) while the Stadium table isn't in ctx
DJSETS_MODULE = "seoul_stadium_djsets"  # s2's DJ sets: the records' field names
L1_FLOOR_M = -6.0             # s5's L1 finished floor (the archive's -6 m level): every riser's foot


def _kit_number(name):
    """A number Kit.luau assigns to name, read as context_plan reads Plan.luau; exactly one assignment."""
    found = re.findall(r"^\s*%s = (-?[0-9.]+)," % re.escape(name), KIT_LUAU.read_text(), re.M)
    if len(found) != 1:
        raise ValueError("seoul_production: Kit.luau assigns %s %d times, expected once" % (name, len(found)))
    return float(found[0])


AVATAR_H = CP["P"]["AVATAR_H"]
LASER_HEAD_CLEAR = _kit_number("LASER_HEAD_CLEAR")


# ---- the core's seams ----------------------------------------------------------------------------------------------

def _stadium(ctx):
    """s2's Stadium table (it runs before this section), or None while seoul_stadium.py isn't written."""
    stadium = ctx.tables.get(STADIUM_KEY) if hasattr(ctx, "tables") else None
    return stadium if stadium else None


def _interfaces(ctx):
    stadium = _stadium(ctx)
    return stadium.get(INTERFACES_KEY, {}) if stadium is not None else {}


def _stadium_value(ctx, key):
    """s2's interface value in plan studs, or its placeholder converted to studs."""
    have = _interfaces(ctx)
    if key in have:
        return have[key]
    m = STADIUM_PLACEHOLDER_M[key]
    return ctx.z(m) if key in STADIUM_HEIGHTS else ctx.studs(m)


def _entrance_keys(ctx, kinds, placeholder):
    """The keys of s2's entrance records of each kind in kinds, kind by kind in kinds' order and each kind's in record
    order, or the placeholder keys while its table holds none of them."""
    stadium = _stadium(ctx)
    records = stadium.get(ENTRANCES_KEY, []) if stadium is not None else []
    if isinstance(records, dict):
        records = list(records.values())
    keys = [r[RECORD["Key"]] for kind in kinds for r in records if r[RECORD["Kind"]] == kind]
    return keys if len(keys) > 0 else list(placeholder)


ENTRANCE_KINDS = (ENTRANCE_KIND["Grand"], ENTRANCE_KIND["Joint"])  # Spots.Entrances: grand records, then joints
EXIT_KINDS = (ENTRANCE_KIND["Exit"],)                               # Spots.Exits


def _placeholders_in_use(ctx):
    have = _interfaces(ctx)
    held = [k for k in STADIUM_PLACEHOLDER_M if k not in have]
    if len(_entrance_keys(ctx, ENTRANCE_KINDS, ())) == 0:
        held.append(ENTRANCES_KEY)
    return held


def _metres(ctx, studs):
    """A length or height in studs back in archive metres, for geometry built in the archive frame."""
    return studs / ctx.studs(1)


def _tables(tables):
    """The Production table, whether s1 passes it alone or with the other sections."""
    return tables["Production"] if "Production" in tables else tables


def _r(v):
    return round(v, PRECISION)


def _v(p):
    return tuple(_r(c) for c in p)


def _beam(ctx, obj):
    b = ctx.beam(obj)
    a, e, w, h = (b["A"], b["B"], b["W"], b["H"]) if isinstance(b, dict) else b
    return dict(Id=obj["id"], A=_v(a), B=_v(e), W=_r(w), H=_r(h))


def _own_axes(obj, s):
    """A box object's size s (archive order, any units) in its own axes (x, y, z): SIZE_YX_ROLES' read swapped."""
    return (s[1], s[0], s[2]) if obj["role"] in SIZE_YX_ROLES else tuple(s)


def _box(ctx, obj):
    b = ctx.box(obj)
    c, s, yaw = (b["C"], b["S"], b["Yaw"]) if isinstance(b, dict) else b
    return dict(Id=obj["id"], C=_v(c), S=_v(_own_axes(obj, s)), Yaw=_r(yaw))


def _pt(ctx, p):
    """An archive point (metres) as a plan point (studs)."""
    x, y = ctx.xy(p[0], p[1])
    return _v((x, y, ctx.z(p[2])))


def _size(ctx, s):
    return _v(ctx.studs(c) for c in s)


# ---- archive geometry (metres, the archive frame) ------------------------------------------------------------------

def _one(ctx, role):
    objs = ctx.role(role)
    if len(objs) != 1:
        raise ValueError("seoul_production: the archive has %d %s, expected one" % (len(objs), role))
    return objs[0]


def _centre_xy(ctx):
    return tuple(_one(ctx, Role.STAGE)["geometry"]["center_xy"])


def _mid(obj):
    g = obj["geometry"]
    if "center" in g:
        return tuple(g["center"])
    if "position_m" in g:
        return tuple(g["position_m"])
    return tuple((a + b) / 2 for a, b in zip(g["start"], g["end"]))


def _azimuth(ctx, p):
    cx, cy = _centre_xy(ctx)
    return math.degrees(math.atan2(p[1] - cy, p[0] - cx)) % 360


def _radius(ctx, p):
    cx, cy = _centre_xy(ctx)
    return math.hypot(p[0] - cx, p[1] - cy)


def _unit(deg):
    return math.cos(math.radians(deg)), math.sin(math.radians(deg))


def _local(origin, deg, p):
    """p's (along, across) coordinates in a frame at origin turned deg."""
    ux, uy = _unit(deg)
    dx, dy = p[0] - origin[0], p[1] - origin[1]
    return dx * ux + dy * uy, -dx * uy + dy * ux


def _world(origin, deg, along, across, z):
    ux, uy = _unit(deg)
    return origin[0] + along * ux - across * uy, origin[1] + along * uy + across * ux, z


def _extent(size, deg, axis_deg):
    """Half extent along axis_deg of a box turned deg with plan size (x, y)."""
    d = math.radians(axis_deg - deg)
    return abs(size[0] / 2 * math.cos(d)) + abs(size[1] / 2 * math.sin(d))


def _angle_gap(a, b):
    return abs((a - b + 180) % 360 - 180)


def sector_of(azimuth):
    """The 1-based sector of an archive azimuth: arcs of 360 / SECTOR_COUNT clockwise from ARRIVAL_AZIMUTH, each
    holding its clockwise-most boundary (sector 1 is [210, 270)). The azimuth is rounded to PRECISION first, so one a
    hair off a boundary takes that boundary's sector."""
    width = 360 / SECTOR_COUNT
    u = (ARRIVAL_AZIMUTH - round(azimuth, PRECISION)) % 360
    if u == 0:
        u = 360
    return math.ceil(u / width - ANGLE_TOL)


def _archive_step(ctx, dx, dy):
    """The archive (x, y) step in metres that moves a point by plan (dx, dy) studs: ctx.xy's linear part inverted."""
    o = ctx.xy(0, 0)
    ax, ay = ctx.xy(1, 0), ctx.xy(0, 1)
    a, c = ax[0] - o[0], ax[1] - o[1]
    b, d = ay[0] - o[0], ay[1] - o[1]
    det = a * d - b * c
    return (d * dx - b * dy) / det, (a * dy - c * dx) / det


def _moved(ctx, obj, dy):
    """A copy of an archive object moved by plan dy studs along plan y (MOVED_KEYS' points); obj stays as it is."""
    sx, sy = _archive_step(ctx, 0, dy)
    g = dict(obj["geometry"])
    for key in MOVED_KEYS:
        if key in g:
            p = list(g[key])
            p[0], p[1] = p[0] + sx, p[1] + sy
            g[key] = p
    return dict(obj, geometry=g)


def _role(ctx, role):
    """ctx.role(role), with each member of a compound in COMPOUND_SHIFT_Y (every PRODUCTION_ROLES object, by the
    archive plinth nearest it) moved by its shift (brief 60's fin): copies, so ctx's archive objects never change."""
    objs = ctx.role(role)
    if role not in PRODUCTION_ROLES:
        return objs
    plinths = ctx.role(Role.PLINTH)
    out = []
    for obj in objs:
        m = _mid(obj)
        i = min(plinths, key=lambda p: math.dist(m[:2], p["geometry"]["center"][:2]))["metadata"]["tower_index"]
        dy = COMPOUND_SHIFT_Y.get(i, 0)
        out.append(_moved(ctx, obj, dy) if dy != 0 else obj)
    return out


def _plinths(ctx):
    return sorted(_role(ctx, Role.PLINTH), key=lambda o: o["metadata"]["tower_index"])


def _by_compound(ctx, role):
    """{tower_index: [objects]}: each object of role (_role's, brief 60's moved compounds moved) with the plinth whose
    centre is nearest it in plan."""
    plinths = _plinths(ctx)
    out = {p["metadata"]["tower_index"]: [] for p in plinths}
    for obj in _role(ctx, role):
        m = _mid(obj)
        best = min(plinths, key=lambda p: math.dist(m[:2], p["geometry"]["center"][:2]))
        out[best["metadata"]["tower_index"]].append(obj)
    return out


def _nearest(objs, p):
    return min(objs, key=lambda o: math.dist(_mid(o)[:2], p[:2]))


# ---- compounds -----------------------------------------------------------------------------------------------------

def _fence_frame(plinth, fences):
    """The fence line in the plinth's frame: its free ends (the gap's posts) and its rectangle's half sizes."""
    g = plinth["geometry"]
    ends = [_local(g["center"], g["rotation_z_deg"], f["geometry"][k]) for f in fences for k in ("start", "end")]
    free = [e for e in ends if sum(1 for o in ends if math.dist(e, o) < POST_TOL) == 1]
    half = (max(abs(e[0]) for e in ends), max(abs(e[1]) for e in ends))
    return sorted(free), half, fences[0]["geometry"]["section_width_m"]


def _gate(ctx, plinth, fences):
    g = plinth["geometry"]
    centre, rot = g["center"], g["rotation_z_deg"]
    free, _, _ = _fence_frame(plinth, fences)
    if len(free) != 2:
        raise ValueError("seoul_production: %s's fence has %d free ends, expected a gap's two"
                         % (plinth["id"], len(free)))
    top = g["center"][2] + g["size"][2] / 2
    hinge = _pt(ctx, _world(centre, rot, free[0][0], free[0][1], top))
    latch = _pt(ctx, _world(centre, rot, free[1][0], free[1][1], top))
    fence_top = max(f["geometry"]["start"][2] + f["geometry"]["section_height_m"] / 2 for f in fences)
    closed = math.degrees(math.atan2(latch[1] - hinge[1], latch[0] - hinge[0]))
    plan_centre = _pt(ctx, centre)
    mid = ((hinge[0] + latch[0]) / 2, (hinge[1] + latch[1]) / 2)
    out = (mid[0] - plan_centre[0], mid[1] - plan_centre[1])
    ox, oy = _unit(closed + 90)
    swing = 90 if ox * out[0] + oy * out[1] > 0 else -90  # the leaf opens outward, away from the compound
    gap = math.dist(hinge[:2], latch[:2])
    return dict(Id=GATE_ID % plinth["metadata"]["tower_index"], Hinge=hinge, Gap=_r(gap),
                Width=_r(gap - 2 * GATE_CLEARANCE), Height=_r(ctx.studs(fence_top - top)),
                ClosedYaw=_r(closed), OpenYaw=_r(closed + swing))


def riser_boxes(ctx):
    """riser_boxes(ctx) -> list of 8 dicts, by compound index 1..8:
        {Index, Id ("house.production.service_riser.NNN"), SourceObjectId (the archive's basement.production_shaft),
         C (x, y, z) plan studs, S (x along Yaw, y, z) studs, Yaw plan degrees}
    Computed from ctx and the archive only (no Stadium table), so s2's section can cut its slab at the same boxes. The
    fit is seoul_production_risers.py's."""
    return _part("seoul_production_risers")["riser_boxes"](ctx)


def rig_envelopes(ctx):
    """rig_envelopes(ctx) -> list of dicts {Id, Role, C (x, y, z) plan studs, S (x along Yaw, y, z) studs, Yaw plan
    degrees}, z above the street: a box round each portal footing, column, column foot, collecting beam and radial
    truss, each enclosing every part built for that member (seoul_production_rig.envelopes, its margins the rig's
    detail). An exposed member's envelopes (every one with its Id: a column's shaft and foot) also carry Exposed, the
    key of the tower whose glass steps behind it (seoul_production_rigtable.EXPOSED); the rest have no such field.
    Computed from ctx and the archive only (and, while the roof exposes no spine curves, the roof's springs or the
    towers' lofts when they are here), never the towers' roof seat, so s4's towers section and its roof seat can keep
    the towers out of them. With the roof's spine curves no truss is built or boxed (answer 123)."""
    return _part("seoul_production_rigtable")["envelopes"](ctx)


def spine_lines(ctx):
    """spine_lines(ctx) -> one spine per radial truss {Azimuth, Source, Seat, Line, Hang, W, H} (plan studs; Line its
    centre line from the seat on the tower's shoe inward, Hang the line the ring hangers attach to, W and H its
    section): the trusses trimmed to their seats, or the roof's spine curves when the roof exposes them
    (seoul_production_spines, seoul_production_rigtable). For the roof to clad; the roof's own functions that this
    reads must not call it."""
    return _part("seoul_production_rigtable")["spine_lines"](ctx)


def _members(ctx, i, role, kind):
    objs = sorted(_by_compound(ctx, role)[i], key=lambda o: o["id"])
    return [kind(ctx, o) for o in objs]


def _pylon(ctx, i):
    def one(role, kind):
        return _members(ctx, i, role, kind)[0]

    modules = []
    for o in sorted(_by_compound(ctx, Role.LINE_ARRAY)[i], key=lambda o: o["metadata"]["array_index"]):
        box = _box(ctx, o)
        box.update(Index=o["metadata"]["array_index"], Aim=_r(ctx.yaw(o["metadata"]["outward_azimuth_deg"])))
        modules.append(box)
    return dict(
        Columns=_members(ctx, i, Role.COLUMN, _beam), Horizontals=_members(ctx, i, Role.HORIZONTAL, _beam),
        Diagonals=_members(ctx, i, Role.DIAGONAL, _beam), Cap=one(Role.CAP, _box),
        Ladder=dict(Stiles=_members(ctx, i, Role.STILE, _beam), Rungs=_members(ctx, i, Role.RUNG, _beam)),
        Platforms=_members(ctx, i, Role.PLATFORM, _box), Guards=_members(ctx, i, Role.GUARD, _beam),
        Tray=one(Role.TRAY, _box),
        Array=dict(Hanger=one(Role.ARRAY_HANGER, _beam), Suspension=one(Role.ARRAY_SUSPENSION, _beam),
                   Modules=modules))


def _compounds(ctx):
    fences = _by_compound(ctx, Role.FENCE)
    risers = {r["Index"]: r for r in riser_boxes(ctx)}
    out = []
    for plinth in _plinths(ctx):
        i = plinth["metadata"]["tower_index"]
        cabinets = []
        for role, kind in CABINET_KIND.items():
            for box in _members(ctx, i, role, _box):
                box["Kind"] = kind
                cabinets.append(box)
        out.append(dict(
            Index=i, Id=plinth["id"], Centre=_pt(ctx, plinth["geometry"]["center"]),
            Yaw=_r(ctx.yaw(plinth["geometry"]["rotation_z_deg"])), Azimuth=plinth["metadata"]["azimuth_deg"],
            Pad=_members(ctx, i, Role.PAD, _box)[0], Plinth=_box(ctx, plinth),
            Fences=[_beam(ctx, o) for o in sorted(fences[i], key=lambda o: o["id"])],
            Gate=_gate(ctx, plinth, fences[i]), Cabinets=cabinets, Riser=risers[i], Pylon=_pylon(ctx, i)))
    return out


# ---- the rig -------------------------------------------------------------------------------------------------------

def _sag_limit(ctx):
    bands = [o["geometry"]["outer_radius_m"] - o["geometry"]["inner_radius_m"] for r in RING_ROLES
             for o in ctx.role(r)]
    return _r(ctx.studs(min(bands)) * RING_SAG_SHARE)


def _pa_hangs(ctx):
    """The ten central PA hangs in plan azimuth order: each hanger with its carrier and modules (top first)."""
    hangers = sorted(ctx.role(Role.PA_HANGER), key=lambda o: ctx.yaw(_azimuth(ctx, _mid(o))) % 360)
    modules = {h["id"]: [] for h in hangers}
    for m in ctx.role(Role.PA_MODULE):
        modules[_nearest(hangers, _mid(m))["id"]].append(m)
    out = []
    for h in hangers:
        carrier = min(ctx.role(Role.PA_CARRIER), key=lambda c: math.dist(c["geometry"]["end"], h["geometry"]["start"]))
        rows = []
        for n, m in enumerate(sorted(modules[h["id"]], key=lambda m: -m["geometry"]["center"][2]), 1):
            box = _box(ctx, m)
            box.update(Index=n, Aim=_r(ctx.yaw(m["metadata"]["audience_facing_azimuth_deg"])))
            rows.append(box)
        out.append(dict(Carrier=_beam(ctx, carrier), Hanger=_beam(ctx, h), Modules=rows))
    return out


def _rig(ctx):
    """The Rig table: seoul_production_rigtable.py's."""
    return _part("seoul_production_rigtable")["rig"](ctx)


# ---- fixtures: the rows' shared shape here; the rows themselves in seoul_production_fixturelist.py -----------------

def _fixture(ctx, obj, family, group, position, yaw, tilt, mount, pylon=NO_PYLON, station=NO_STATION, size=None):
    """One fixture row; position in archive metres, yaw in archive degrees."""
    source = obj["id"] if obj is not None else NO_SOURCE
    return dict(Id=source, SourceObjectId=source,
                Family=family, Group=group, Sector=sector_of(_azimuth(ctx, position)), Station=station,
                Pylon=pylon, Position=_xyz(_pt(ctx, position)), Yaw=_r(ctx.yaw(yaw)), Tilt=tilt,
                Size=_xyz(size if size is not None else _size(ctx, obj["geometry"]["size"])), Mount=mount, **NO_LASER)


def _xyz(p):
    """A client point or size (fixture rows, zone rows): {x, y, z}."""
    return dict(x=p[0], y=p[1], z=p[2])


def _tuple(p):
    return p["x"], p["y"], p["z"]


def _hang(fixtures, row, ring, family_key):
    """A hung ring unit's row with its Position lowered so its model, at its archive size, meets its Rig.Rings ring's
    underside (ZMin): the fixtures module's hang_reach under it, floored to PRECISION so it never rises past."""
    reach = fixtures.hang_reach(family_key, _tuple(row["Size"]), row["Tilt"])
    scale = 10 ** PRECISION
    row["Position"]["z"] = math.floor((ring["ZMin"] - reach) * scale) / scale
    return row


def dropped_ring_heads(ctx):
    """The archive ring heads no fixture stands for (brief 46 answer 1): the places a ring doesn't keep, by id."""
    keeps = _part("seoul_production_rings")["keeps_head"]
    ids = sorted(o["id"] for o in ctx.role(Role.RING_HEAD))
    return [i for k, i in enumerate(ids) if not keeps(k)]


def _podium(ctx):
    """s2's interfaces holding the podium's keys: the Stadium table's, or seoul_stadium.interfaces(ctx) while that table
    isn't in ctx (then without djApproach, which needs the built stage)."""
    have = _interfaces(ctx)
    if PODIUM_KEYS["Sets"] in have:
        return have
    import importlib  # s2's facade, loaded only on this path

    return importlib.import_module(STADIUM_MODULE).interfaces(ctx)


def _mean(points):
    return _v(sum(p[i] for p in points) / len(points) for i in range(3))


# ---- sound, spots, detail: seoul_production_spots.py (its siblings read these three through this file) -------------

def _spots(ctx):
    """b4's spots: seoul_production_spots.spots."""
    return _part("seoul_production_spots")["spots"](ctx)


def _detail(ctx):
    """The Detail table: seoul_production_spots.detail."""
    return _part("seoul_production_spots")["detail"](ctx)


def _monitors(ctx):
    """The perimeter monitors' rows: seoul_production_spots.monitors."""
    return _part("seoul_production_spots")["monitors"](ctx)


def fascia(ctx):
    """The washes' mount surface, s2's inner fascia: {Id, Centre (x, y) plan studs, R the facets' apothem in studs,
    Facet the step between its vertices in plan degrees}."""
    stage = _one(ctx, Role.STAGE)["geometry"]
    return dict(Id=WASH_MOUNT_ID, Centre=ctx.xy(*stage["center_xy"]),
                R=_stadium_value(ctx, "washR") * math.cos(math.radians(FASCIA_FACET_DEG / 2)), Facet=FASCIA_FACET_DEG)


def section(ctx):
    rows, spots = _part("seoul_production_fixturelist"), _part("seoul_production_spots")
    compounds = _compounds(ctx)
    rig = _rig(ctx)
    runs = rows["led_runs"](ctx, rig)
    fixtures = rows["fixture_rows"](ctx, rig, rows["led_fixtures"](ctx, rig, runs), compounds)
    keys = {f["Id"]: f["BindingKey"] for f in fixtures}
    table = dict(
        Names=NAMES, Compounds=compounds, Rig=rig, Fixtures=fixtures, Sensors=spots["point_rows"](ctx, Role.SENSOR),
        Monitors=spots["monitors"](ctx), SoundPoints=spots["sound_points"](ctx, compounds, rig),
        Spots=spots["spots"](ctx), Detail=spots["detail"](ctx), Finish=dict(FINISH),
        ArchDomains=rows["arch_domains"](rig, runs))
    parts, show = _part("seoul_production_rows")["build"](ctx, table, fascia(ctx),
                                                          [dict(r, BindingKey=keys[r["Id"]]) for r in runs])
    # Show: plain data for the Luau constructor, which applies VenueNames' venue attribute and rig tag to the Models
    # row Show.Rig names, and each run's marks (VenueNames' run attribute, venue attribute and fixture tag) to the
    # Models row each Show.Runs entry names.
    table.update(parts, Show=show)
    return table


def _plan_azimuth(p, centre):
    return math.degrees(math.atan2(p[1] - centre[1], p[0] - centre[0])) % 360


# ---- the sibling scripts: loaded only here, inside functions -------------------------------------------------------

def _part(stem):
    """A sibling script's namespace, loaded by path when called (it loads this file in turn)."""
    return runpy.run_path(str(HERE / (stem + ".py")), run_name="notmain")


def checks(ctx, tables):
    """The section's checks: seoul_production_checks.py."""
    return _part("seoul_production_checks")["checks"](ctx, tables)


def client(ctx, tables):
    """SeoulShowPlan.Production: seoul_production_client.py."""
    return _part("seoul_production_client")["client"](ctx, tables)
