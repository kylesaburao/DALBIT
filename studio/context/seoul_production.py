#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the production section of SeoulPlan, s3's.

The eight compounds and their pylons, the overhead rig, every fixture with its stable id, the sound points and the
crowd and DJ spots, in plan studs. The contract is docs/detail-notes/seoul/production.md; the archive
(docs/detail-notes/seoul/archive/geometry/chunks: production, rigging, experience, stage, basement) is authoritative
for construction, read as data through s1's ctx.

API (s1's seoul_plan.py loads this file with runpy and calls these with its ctx):
    section(ctx) -> dict            the Production table
    checks(ctx, tables) -> list     (passed, message) pairs
    client(ctx, tables) -> dict     SeoulShowPlan.Production
    riser_boxes(ctx) -> list        the eight service riser boxes (s2 cuts its slab at their plan bounding boxes)

ctx gives role(name) (archive objects with that role), xy(x_m, y_m) and z(m) (plan studs), studs(m), yaw(deg) (an
archive angle to a plan yaw, Kit.yaw's convention), beam(obj) and box(obj). Only _beam and _box know the shape
those two return, and only _stadium knows how the Stadium table is reached.

Shapes: a point is (x, y, z) in plan studs, z above the street; a size is (x, y, z) in studs in the piece's own
axes, x along its Yaw; a beam is {Id, A, B, W, H}; a box is {Id, C, S, Yaw}. Fixture rows and the client's zone rows
carry their points and sizes as {x, y, z} (the manifest's PlanVec). Every yaw is a plan yaw in degrees. No field
is ever None (the core's writer takes none): rows in one list share one shape, with the NO_* sentinels below.
Angles named azimuth without "plan" are the archive's (degrees counter-clockwise from archive +x about the stage
centre); the client's Azimuth is the plan angle.
"""
import math
import re
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")  # by path, as seoul_plan.py loads it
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
              Reveal="Reveal")
GROUP = dict(Ring="ring", Pylon="pylon", Drum="drum", Platform="platform")
ZONE = dict(Floor="floor", SectorPrefix="sector.", PylonPrefix="pylon.")
NAMES = dict(Venue="hanmadang", Family=FAMILY, Group=GROUP, Zone=ZONE)
TOPOLOGY = dict(Surface="surface", Volume="volume")  # ShowNames.Topology's values used here
CABINET_KIND = {Role.DISTRIBUTION: "Distribution", Role.NETWORK: "Network", Role.HAZE: "Haze"}
FAMILY_ORDER = ("Head", "Laser", "LedBar", "Haze", "Speaker", "Wash", "Reveal")
# Fixture rows that name a member built elsewhere in the table (a haze cabinet, a speaker module): data references,
# not a second part.
REFERENCE_FAMILIES = ("Haze", "Speaker")
# Sentinels: rows in one list share one shape and the core's writer takes no None, so a field that doesn't apply
# holds one of these.
NO_STATION = 0      # a fixture's Station when it isn't a platform fixture (stations are 1..10)
NO_PYLON = 0        # a fixture's Pylon when it isn't a pylon fixture (pylons are 1..8)
NO_SOURCE = ""      # a fixture's SourceObjectId when it has no archive object (the drum washes)
NO_PARENT = ""      # a zone's ParentId when it has no parent
FOCUS_AT_CENTRE = 0  # a zone's FocusHeight (studs above its Center) when its patterns aim at the centre's height
SOUND_PREFIX = dict(Pylon="Pylon", Pa="Pa")  # SoundPoints names: Pylon01..Pylon08, Pa01..Pa10

# New ids (no archive object): "house.<archive group>.<role>.<nnn>", s1's form.
WASH_ID = "house.rigging.drum_wash.%03d"
REVEAL_ID = "house.stage.platform_reveal.%02d"
GATE_ID = "house.production.compound_gate.%03d"
RISER_ID = "house.production.service_riser.%03d"

# Brief 42's acceptance counts (answers 22 and 24, the contract's Counts).
FIXTURE_COUNTS = dict(Head=72, Laser=28, LedBar=24, Haze=8, Speaker=124, Wash=24, Reveal=10)
GROUP_COUNTS = dict(Head={"pylon": 24, "ring": 48}, Laser={"pylon": 16, "ring": 12},
                    Speaker={"pylon": 64, "ring": 60})
PYLON_COUNTS = dict(Columns=4, Horizontals=44, Diagonals=20, Stiles=2, Rungs=57, Platforms=2, Guards=2, Modules=8)
TRUSS_COUNTS = dict(Chords=2, Verticals=10, Diagonals=9)
PA_MODULES = 6
COMPOUND_COUNT = 8
SECTOR_COUNT = 6
WASH_COUNT = 24
SOUND_POINT_COUNT = 18

# The sectors: SECTOR_COUNT equal arcs numbered clockwise from the grand entrance on the arrival axis (answers 13,
# 14: the archive's south faces the city), so their boundaries fall on the three radial trusses and their mid-lines.
ARRIVAL_AZIMUTH = 270
QUARTER_TURN = 90

# Finishes (answer 20: existing swatches only), as s1's row prefixes: PALETTE + a Kit.Palette entry, CONTEXT + a
# Context.Finish entry. Keyed by archive material, then by the detail roles the constructor adds.
PALETTE = "P:"
CONTEXT = "F:"
KIT_PALETTE_LUAU = KIT_LUAU.parent.parent / "services" / "ReplicatedStorage" / "DalbitShared" / "KitPalette.luau"
FINISH = dict(
    concrete=PALETTE + "Concrete",      # pads, plinths, footings: board-formed concrete
    structural=PALETTE + "Fin",         # pylon frames, trusses, collectors, carriers: dark bronze steel
    steel_light=PALETTE + "Stainless",  # caps, ladders, landings, megacolumns, the light rings, hangers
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
)

# Detail rules.
RING_SAG_SHARE = 0.1      # a ring's chord sags at most this share of the narrowest ring's radial band: reads round
CLIMB_PITCH_SHARE = 1 / 3  # ladder rungs at most a third of a standing avatar apart, so each step reaches the next
GATE_CLEARANCE = 0.1      # studs each side between the gate leaf and its posts: the leaf swings free
FLOOR_EDGE_MARGIN = 2     # studs the dance floor stops short of the drum's inside face: no one stands on the wall
MONITOR_CLEAR = 2         # studs: the side of the square kept clear round a perimeter monitor's mast
HEAD_TILT_MAX_DEG = 30    # the stadium heads tilt up to this far above level (+pi/6), past ECLIPSE's halo limit
PYLON_ZONE_SPREAD = 1     # a pylon zone's half width per stud of its heads' height: a 45 degree cone's footprint

# s2's provisional stadium values (archive metres and degrees), each a placeholder until s2's Stadium table, read
# through _stadium_value.
STADIUM_PLACEHOLDER = dict(
    inner_face_r=67.0,                        # the concourse roof's inner fascia: the washes' plane, the floor's edge
    wash_band=(8.0, 9.0),                     # the washes' mount band on that fascia, z
    inner_face_openings=(),                   # (start, sweep) arcs: the inner fascia is continuous
    inner_face_id="house.stadium.inner_fascia.001",  # the washes' Mount
    drum_top=20.1,                            # the finned drum's top (answer 15)
    fin_r=75.6,                               # the fins' outer reach
    deck_opening_r=4.0,                       # the deck's centre opening (the stair's head; answers 44, 45)
    reveal_keys=tuple("Reveal%02d" % n for n in range(1, 11)),  # s2's reveal models, by station
    entrances=("GalleryA", "GalleryB", "GalleryC", "Arrival"),  # s2's grand entrance keys
    exits=tuple("Exit%02d" % n for n in range(1, 13)),          # s2's exit keys
)


def _kit_number(name):
    """A number Kit.luau assigns to name, read as context_plan reads Plan.luau; exactly one assignment."""
    found = re.findall(r"^\s*%s = (-?[0-9.]+)," % re.escape(name), KIT_LUAU.read_text(), re.M)
    if len(found) != 1:
        raise ValueError("seoul_production: Kit.luau assigns %s %d times, expected once" % (name, len(found)))
    return float(found[0])


AVATAR_H = CP["P"]["AVATAR_H"]
LASER_HEAD_CLEAR = _kit_number("LASER_HEAD_CLEAR")
# ECLIPSE's head limits (EclipseManifest.limits: pan +-PanHalfTurns half turns, the Rave cones' moment speeds and
# acceleration); the stadium's heads share them until its Kit.ShowVenues entry names its own.
PAN_HALF_TURNS = _kit_number("PanHalfTurns")
PAN_SPEED_DEG = _kit_number("MomentPanSpeed")
TILT_SPEED_DEG = _kit_number("MomentTiltSpeed")
ACCEL_DEG = _kit_number("MomentAccel")


# ---- the core's seams ----------------------------------------------------------------------------------------------

def _stadium(ctx):
    """s2's Stadium table (it runs before this section), or None while seoul_stadium.py isn't written."""
    stadium = ctx.tables.get("Stadium") if hasattr(ctx, "tables") else None
    return stadium if stadium else None


def _placeholders_in_use(ctx):
    stadium = _stadium(ctx)
    return [k for k in STADIUM_PLACEHOLDER if stadium is None or k not in stadium]


def _stadium_value(ctx, key):
    stadium = _stadium(ctx)
    if stadium is not None and key in stadium:
        return stadium[key]
    return STADIUM_PLACEHOLDER[key]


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


def _box(ctx, obj):
    b = ctx.box(obj)
    c, s, yaw = (b["C"], b["S"], b["Yaw"]) if isinstance(b, dict) else b
    return dict(Id=obj["id"], C=_v(c), S=_v(s), Yaw=_r(yaw))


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
    holding its clockwise-most boundary (sector 1 is [210, 270))."""
    width = 360 / SECTOR_COUNT
    u = (ARRIVAL_AZIMUTH - azimuth) % 360
    if u == 0:
        u = 360
    return math.ceil(u / width - ANGLE_TOL)


def _plinths(ctx):
    return sorted(ctx.role(Role.PLINTH), key=lambda o: o["metadata"]["tower_index"])


def _by_compound(ctx, role):
    """{tower_index: [objects]}: each object of role with the plinth whose centre is nearest it in plan."""
    plinths = _plinths(ctx)
    out = {p["metadata"]["tower_index"]: [] for p in plinths}
    for obj in ctx.role(role):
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


def _route_direction(ctx, centre):
    route = min(ctx.role(Role.CABLE_ROUTE), key=lambda o: math.dist(o["geometry"]["points_m"][0][:2], centre[:2]))
    pts = route["geometry"]["points_m"]
    return math.degrees(math.atan2(pts[-1][1] - pts[0][1], pts[-1][0] - pts[0][0]))


def _riser_across(blocked, limit):
    """The riser's offset across its face nearest the face's middle: within +-limit, outside every blocked
    (lo, hi) interval of offsets (touching allowed)."""
    candidates = [0.0] + [v for lo, hi in blocked for v in (lo, hi)]
    ok = [c for c in candidates if abs(c) <= limit + FIT_TOL and not any(lo < c < hi for lo, hi in blocked)]
    if not ok:
        return None
    return min(ok, key=abs)


def _riser(ctx, index, plinth, fences, cabinets):
    """One riser box: the archive shaft's section, its long side along the route, at the plinth face whose outward
    normal is nearest the compound's buried cable route (the contract; the archive's shaft sits at the plinth's
    centre). It stands inside the fence and the plinth (its plan bounding box too, where s2 cuts the slab), and
    slides along that face to clear the cabinets standing over it."""
    g = plinth["geometry"]
    centre, rot = g["center"], g["rotation_z_deg"]
    shaft = _nearest(ctx.role(Role.SHAFT), centre)
    sg = shaft["geometry"]
    across, depth = sg["size"][0], sg["size"][1]  # the shaft's x across the face, its longer y along the route
    route = _route_direction(ctx, centre)
    k = max(range(4), key=lambda i: math.cos(math.radians(rot + 90 * i - route)))
    normal = rot + 90 * k
    plinth_half = (g["size"][0] / 2, g["size"][1] / 2) if k % 2 == 0 else (g["size"][1] / 2, g["size"][0] / 2)
    _, fence_half, fence_t = _fence_frame(plinth, fences)
    fence_half = fence_half if k % 2 == 0 else (fence_half[1], fence_half[0])
    aabb = (_extent((depth, across), normal, 0), _extent((depth, across), normal, 90))
    ext_n = _extent((2 * aabb[0], 2 * aabb[1]), 0, normal)
    ext_t = _extent((2 * aabb[0], 2 * aabb[1]), 0, normal + 90)
    s_n = min(plinth_half[0] - ext_n, fence_half[0] - fence_t / 2 - depth / 2)
    blocked = []
    for cab in cabinets:
        cg = cab["geometry"]
        cn, ct = _local(centre, normal, cg["center"])
        if abs(cn - s_n) < _extent(cg["size"], cg["rotation_z_deg"], normal) + depth / 2:
            reach = _extent(cg["size"], cg["rotation_z_deg"], normal + 90) + across / 2
            blocked.append((ct - reach, ct + reach))
    s_t = _riser_across(blocked, min(plinth_half[1] - ext_t, fence_half[1] - fence_t / 2 - across / 2))
    if s_t is None:
        raise ValueError("seoul_production: %s has no clear place for its riser on its route face" % plinth["id"])
    c = _world(centre, normal, s_n, s_t, sg["center"][2])
    return dict(Index=index, Id=RISER_ID % index, SourceObjectId=shaft["id"], C=_pt(ctx, c),
                S=_size(ctx, (depth, across, sg["size"][2])), Yaw=_r(ctx.yaw(normal)))


def riser_boxes(ctx):
    """riser_boxes(ctx) -> list of 8 dicts, by compound index 1..8:
        {Index, Id ("house.production.service_riser.NNN"), SourceObjectId (the archive's basement.production_shaft),
         C (x, y, z) plan studs, S (x along Yaw, y, z) studs, Yaw plan degrees}
    Computed from ctx and the archive only (no Stadium table), so s2's section can cut its slab at the same boxes."""
    fences = _by_compound(ctx, Role.FENCE)
    out = []
    for plinth in _plinths(ctx):
        i = plinth["metadata"]["tower_index"]
        cabinets = [o for role in CABINET_KIND for o in _by_compound(ctx, role)[i]]
        out.append(_riser(ctx, i, plinth, fences[i], cabinets))
    return out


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


def _segments(radius, sag):
    n = 3
    while radius * (1 - math.cos(math.pi / n)) > sag:
        n += 1
    return n


def _rings(ctx):
    sag = _sag_limit(ctx)
    out = []
    for role in RING_ROLES:
        o = _one(ctx, role)
        g = o["geometry"]
        cx, cy = ctx.xy(*g["center_xy"])
        outer = ctx.studs(g["outer_radius_m"])
        out.append(dict(Id=o["id"], Role=role, Centre=_v((cx, cy)), InnerR=_r(ctx.studs(g["inner_radius_m"])),
                        OuterR=_r(outer), ZMin=_r(ctx.z(g["z_min"])), ZMax=_r(ctx.z(g["z_max"])),
                        Segments=_segments(outer, sag)))
    return out


def _trusses(ctx):
    azimuths = sorted({round(_azimuth(ctx, _mid(o)), PRECISION) for o in ctx.role(Role.CHORD)})
    out = [dict(Azimuth=a, Chords=[], Verticals=[], Diagonals=[]) for a in azimuths]
    for role, key in ((Role.CHORD, "Chords"), (Role.VERTICAL, "Verticals"), (Role.TRUSS_DIAGONAL, "Diagonals")):
        for o in sorted(ctx.role(role), key=lambda o: o["id"]):
            a = _azimuth(ctx, _mid(o))
            truss = min(out, key=lambda t: _angle_gap(t["Azimuth"], a))
            truss[key].append(_beam(ctx, o))
    return out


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
    def all_of(role, kind):
        return [kind(ctx, o) for o in sorted(ctx.role(role), key=lambda o: o["id"])]

    return dict(Footings=all_of(Role.FOOTING, _box), Columns=all_of(Role.MEGACOLUMN, _box),
                Beams=all_of(Role.COLLECTOR, _beam), Trusses=_trusses(ctx), Hangers=all_of(Role.PRIMARY_HANGER, _beam),
                Rings=_rings(ctx), CrossMembers=all_of(Role.CROSS, _beam), Pa=_pa_hangs(ctx))


# ---- fixtures ------------------------------------------------------------------------------------------------------

def _face(obj, aim_deg):
    """The centre of a box's face toward aim_deg (archive metres)."""
    g = obj["geometry"]
    reach = _extent(g["size"], g["rotation_z_deg"], aim_deg)
    ux, uy = _unit(aim_deg)
    return g["center"][0] + reach * ux, g["center"][1] + reach * uy, g["center"][2]


def _fixture(ctx, obj, family, group, position, yaw, tilt, mount, pylon=NO_PYLON, station=NO_STATION, size=None):
    """One fixture row; position in archive metres, yaw in archive degrees."""
    source = obj["id"] if obj is not None else NO_SOURCE
    return dict(Id=source, SourceObjectId=source,
                Family=family, Group=group, Sector=sector_of(_azimuth(ctx, position)), Station=station,
                Pylon=pylon, Position=_xyz(_pt(ctx, position)), Yaw=_r(ctx.yaw(yaw)), Tilt=tilt,
                Size=_xyz(size if size is not None else _size(ctx, obj["geometry"]["size"])), Mount=mount)


def _xyz(p):
    """A client point or size (fixture rows, zone rows): {x, y, z}."""
    return dict(x=p[0], y=p[1], z=p[2])


def _tuple(p):
    return p["x"], p["y"], p["z"]


def _head_yaw(ctx, p):
    """A head's mount yaw (archive degrees): mount-local -Z faces the stadium centre, as EclipseManifest's ring
    heads, so its plan Yaw is its plan azimuth about the centre plus a quarter turn: in archive degrees, its archive
    azimuth plus that quarter turn (the transform turns both alike)."""
    return _azimuth(ctx, p) + QUARTER_TURN


def _pylon_fixtures(ctx):
    out = []
    for i, heads in _by_compound(ctx, Role.PYLON_HEAD).items():
        columns = _by_compound(ctx, Role.COLUMN)[i]
        for o in heads:
            p = tuple(o["geometry"]["center"])
            out.append(_fixture(ctx, o, FAMILY["Head"], GROUP["Pylon"], p, _head_yaw(ctx, p), -90,
                                _nearest(columns, p)["id"], pylon=i))
        for o in _by_compound(ctx, Role.PYLON_LASER)[i]:
            rot = o["geometry"]["rotation_z_deg"]
            out.append(_fixture(ctx, o, FAMILY["Laser"], GROUP["Pylon"], _face(o, rot), rot, 0,
                                _nearest(columns, _mid(o))["id"], pylon=i))
        for o in _by_compound(ctx, Role.HAZE)[i]:
            g = o["geometry"]
            nozzle = (g["center"][0], g["center"][1], g["center"][2] + g["size"][2] / 2)  # the cabinet's top centre
            out.append(_fixture(ctx, o, FAMILY["Haze"], GROUP["Pylon"], nozzle, _azimuth(ctx, nozzle) + 180, 0,
                                o["id"], pylon=i))
        suspension = _by_compound(ctx, Role.ARRAY_SUSPENSION)[i][0]["id"]
        for o in _by_compound(ctx, Role.LINE_ARRAY)[i]:
            aim = o["metadata"]["outward_azimuth_deg"]
            out.append(_fixture(ctx, o, FAMILY["Speaker"], GROUP["Pylon"], _face(o, aim), aim, 0, suspension,
                                pylon=i))
    return out


def _ring_fixtures(ctx):
    rings = [_one(ctx, r) for r in RING_ROLES]

    def ring_of(p):
        r = _radius(ctx, p)
        g = min(rings, key=lambda o: abs((o["geometry"]["inner_radius_m"] + o["geometry"]["outer_radius_m"]) / 2 - r))
        return g["id"]

    out = []
    for o in ctx.role(Role.RING_HEAD):
        p = tuple(o["geometry"]["center"])
        out.append(_fixture(ctx, o, FAMILY["Head"], GROUP["Ring"], p, _head_yaw(ctx, p), -90, ring_of(p)))
    for o in ctx.role(Role.LED_BAR):
        p = tuple(o["geometry"]["center"])
        out.append(_fixture(ctx, o, FAMILY["LedBar"], GROUP["Ring"], p, o["geometry"]["rotation_z_deg"], -90,
                            ring_of(p)))
    for o in ctx.role(Role.RING_LASER):
        rot = o["geometry"]["rotation_z_deg"]
        out.append(_fixture(ctx, o, FAMILY["Laser"], GROUP["Ring"], _face(o, rot), rot, 0, ring_of(_mid(o))))
    for hang in _pa_hangs(ctx):
        for row in hang["Modules"]:
            o = next(m for m in ctx.role(Role.PA_MODULE) if m["id"] == row["Id"])
            aim = o["metadata"]["audience_facing_azimuth_deg"]
            out.append(_fixture(ctx, o, FAMILY["Speaker"], GROUP["Ring"], _face(o, aim), aim, 0, hang["Hanger"]["Id"]))
    return out


def _compound_radius(ctx):
    plinths = _plinths(ctx)
    return sum(_radius(ctx, p["geometry"]["center"]) for p in plinths) / len(plinths)


def _drum_washes(ctx):
    """WASH_COUNT washes on the drum's inside face, evenly spaced and offset half a step from the arrival axis, so
    the grid is symmetric about the grand entrance and clear of the truss lines; ids by plan azimuth ascending, as
    the counters and the PA hangs. Each aims in and
    down at the floor midway between the compounds and the face. Its body is a ring head's size until a wash model
    is designed."""
    face_r = _stadium_value(ctx, "inner_face_r")
    band = _stadium_value(ctx, "wash_band")
    mount_z = (band[0] + band[1]) / 2
    head = ctx.role(Role.RING_HEAD)[0]["geometry"]["size"]
    floor_z = _one(ctx, Role.STAGE)["geometry"]["z_min"]
    target_r = (_compound_radius(ctx) + face_r) / 2
    r = face_r - head[0] / 2
    tilt = _r(-math.degrees(math.atan2(mount_z - floor_z, r - target_r)))
    cx, cy = _centre_xy(ctx)
    step = 360 / WASH_COUNT
    azimuths = sorted(((ARRIVAL_AZIMUTH + step / 2 + step * k) % 360 for k in range(WASH_COUNT)),
                      key=lambda a: ctx.yaw(a) % 360)
    out = []
    for n, a in enumerate(azimuths, 1):
        ux, uy = _unit(a)
        row = _fixture(ctx, None, FAMILY["Wash"], GROUP["Drum"], (cx + r * ux, cy + r * uy, mount_z), a + 180, tilt,
                       _stadium_value(ctx, "inner_face_id"), size=_size(ctx, head))
        row.update(Id=WASH_ID % n)
        out.append(row)
    return out


def _stations(ctx):
    """[(station, archive azimuth in [0, 360), dj_location object)] by station."""
    rows = [(o["metadata"]["station_number"], o["metadata"]["azimuth_deg"] % 360, o) for o in ctx.role(Role.DJ)]
    return sorted(rows, key=lambda r: r[0])


def _reveals(ctx):
    """The platform reveal: one segment per station on the stage's lighting reveal, at its station's azimuth."""
    reveal = _one(ctx, Role.REVEAL)
    g = reveal["geometry"]
    mid_r = (g["inner_radius_m"] + g["outer_radius_m"]) / 2
    z = (g["z_min"] + g["z_max"]) / 2
    stations = _stations(ctx)
    size = _size(ctx, (2 * math.pi * mid_r / len(stations), g["outer_radius_m"] - g["inner_radius_m"],
                       g["z_max"] - g["z_min"]))
    cx, cy = g["center_xy"]
    keys = _stadium_value(ctx, "reveal_keys")
    out = []
    for station, a, _ in stations:
        ux, uy = _unit(a)
        row = _fixture(ctx, None, FAMILY["Reveal"], GROUP["Platform"], (cx + mid_r * ux, cy + mid_r * uy, z),
                       a, 0, reveal["id"], station=station, size=size)
        row.update(Id=REVEAL_ID % station, SourceObjectId=reveal["id"], BindingKey=keys[station - 1])
        out.append(row)
    return out


def _fixtures(ctx):
    rows = _pylon_fixtures(ctx) + _ring_fixtures(ctx) + _drum_washes(ctx) + _reveals(ctx)
    return sorted(rows, key=lambda f: (FAMILY_ORDER.index(f["Family"]), f["Id"]))


def _fixture_sizes(ctx):
    """Detail.Fixture: each fixture role's model size (studs), from its archive objects (one size per role)."""
    out = {}
    for role in (Role.PYLON_HEAD, Role.RING_HEAD, Role.PYLON_LASER, Role.RING_LASER, Role.LED_BAR, Role.HAZE,
                 Role.LINE_ARRAY, Role.PA_MODULE):
        sizes = {tuple(o["geometry"]["size"]) for o in ctx.role(role)}
        if len(sizes) != 1:
            raise ValueError("seoul_production: %s comes in %d sizes, expected one" % (role, len(sizes)))
        out["".join(w.title() for w in role.split("_"))] = _size(ctx, sizes.pop())
    return out


# ---- sound, spots, detail ------------------------------------------------------------------------------------------

def _sound_points(ctx, compounds, rig):
    out = []
    for c in compounds:
        mods = c["Pylon"]["Array"]["Modules"]
        out.append(dict(Name="%s%02d" % (SOUND_PREFIX["Pylon"], c["Index"]), Position=_mean([m["C"] for m in mods]),
                        Yaw=mods[0]["Aim"]))
    for n, hang in enumerate(rig["Pa"], 1):
        mods = hang["Modules"]
        out.append(dict(Name="%s%02d" % (SOUND_PREFIX["Pa"], n), Position=_mean([m["C"] for m in mods]),
                        Yaw=mods[0]["Aim"]))
    return out


def _mean(points):
    return _v(sum(p[i] for p in points) / len(points) for i in range(3))


def _fence_box(ctx, compound_plinth, fences):
    g = compound_plinth["geometry"]
    _, half, t = _fence_frame(compound_plinth, fences)
    centre = (g["center"][0], g["center"][1], g["center"][2])
    return dict(Id=compound_plinth["id"], C=_pt(ctx, centre),
                S=_size(ctx, (2 * half[0] + t, 2 * half[1] + t, g["size"][2])), Yaw=_r(ctx.yaw(g["rotation_z_deg"])))


def _floor(ctx):
    stage = _one(ctx, Role.STAGE)["geometry"]
    cx, cy = ctx.xy(*stage["center_xy"])
    z = ctx.z(stage["z_min"])
    fences = _by_compound(ctx, Role.FENCE)
    exclusions = [_fence_box(ctx, p, fences[p["metadata"]["tower_index"]]) for p in _plinths(ctx)]
    for o in sorted(ctx.role(Role.MONITOR), key=lambda o: o["id"]):
        p = _pt(ctx, o["geometry"]["position_m"])
        exclusions.append(dict(Id=o["id"], C=_v((p[0], p[1], (z + p[2]) / 2)),
                               S=_v((MONITOR_CLEAR, MONITOR_CLEAR, p[2] - z)), Yaw=0))
    return dict(Centre=_v((cx, cy, z)), InnerR=_r(ctx.studs(stage["radius_m"])),
                OuterR=_r(ctx.studs(_stadium_value(ctx, "inner_face_r")) - FLOOR_EDGE_MARGIN), Z=_r(z),
                Exclusions=exclusions)


def _spots(ctx):
    """b4's spots. Counters run round the ring by plan azimuth ascending (b4 spreads DJs by index and walks by angle);
    each Approach runs from the deck's centre opening (the stair's head) across the deck to its Stand."""
    stage = _one(ctx, Role.STAGE)["geometry"]
    cx, cy = stage["center_xy"]
    deck = stage["z_max"]
    opening = _stadium_value(ctx, "deck_opening_r")
    rows = []
    for station, a, o in _stations(ctx):
        ux, uy = _unit(a)
        stand = _pt(ctx, o["geometry"]["position_m"])
        rim = _pt(ctx, (cx + opening * ux, cy + opening * uy, deck))
        rows.append((ctx.yaw(a) % 360, station, o["id"], stand, rim))
    rows.sort()
    counters = [dict(Id=i, Station=s, Stand=stand) for _, s, i, stand, _ in rows]  # no Wait or Gear (b4: absent)
    approach = [dict(Station=s, Points=[rim, stand]) for _, s, _, stand, rim in rows]
    floor = _floor(ctx)
    face = ctx.studs(_stadium_value(ctx, "inner_face_r"))
    top = ctx.z(_stadium_value(ctx, "drum_top"))
    fc = floor["Centre"]
    return dict(Counters=counters, Approach=approach, Floor=floor,
                Entrances=list(_stadium_value(ctx, "entrances")), Exits=list(_stadium_value(ctx, "exits")),
                Zone=dict(Min=_v((fc[0] - face, fc[1] - face, fc[2])), Max=_v((fc[0] + face, fc[1] + face, top))))


def _detail(ctx):
    counter_top = max(o["geometry"]["z_max"] for o in ctx.role(Role.COUNTER))
    return dict(
        RingSag=_sag_limit(ctx),
        ClimbPitch=_r(AVATAR_H * CLIMB_PITCH_SHARE),
        # Kit's laser rule (Kit.Detail.LASER_MIN_Z): the highest standable surface the beams pass over, plus a
        # standing avatar and LASER_HEAD_CLEAR. The lasers aim level and outward over the floor and the deck, whose
        # highest top is the DJ counters'; the pylon landings stand behind the pylon lasers' lenses, not under a beam.
        LaserMinZ=_r(ctx.z(counter_top) + AVATAR_H + LASER_HEAD_CLEAR),
        GateClearance=GATE_CLEARANCE,
        Fixture=_fixture_sizes(ctx),
    )


def _point_rows(ctx, role):
    return [dict(Id=o["id"], Position=_pt(ctx, o["geometry"]["position_m"]))
            for o in sorted(ctx.role(role), key=lambda o: o["id"])]


def section(ctx):
    compounds = _compounds(ctx)
    rig = _rig(ctx)
    return dict(
        Compounds=compounds, Rig=rig, Fixtures=_fixtures(ctx), Sensors=_point_rows(ctx, Role.SENSOR),
        Monitors=_point_rows(ctx, Role.MONITOR), SoundPoints=_sound_points(ctx, compounds, rig), Spots=_spots(ctx),
        Detail=_detail(ctx), Finish=dict(FINISH))


# ---- checks --------------------------------------------------------------------------------------------------------

SKIP_WALK = ("Fixtures", "SoundPoints", "Spots", "Detail", "Finish")


def _walk_ids(node, out):
    if isinstance(node, dict):
        if "Id" in node:
            out.append(node["Id"])
        for v in node.values():
            _walk_ids(v, out)
    elif isinstance(node, (list, tuple)):
        for v in node:
            _walk_ids(v, out)


def _built_ids(prod):
    """Every id the constructor builds a piece for: the members, the counters, and the fixtures that are not
    references to a member."""
    out = []
    for k, v in prod.items():
        if k == "Compounds":
            for c in v:  # a compound's own Id is its plinth's, built once as its Plinth
                _walk_ids([w for kk, w in c.items() if kk != "Id"], out)
        elif k not in SKIP_WALK:
            _walk_ids(v, out)
    out += [c["Id"] for c in prod["Spots"]["Counters"]]
    out += [f["Id"] for f in prod["Fixtures"] if f["Family"] not in REFERENCE_FAMILIES]
    return out


def _check_one_for_one(ctx, prod):
    built = _built_ids(prod)
    counts = {}
    for i in built:
        counts[i] = counts.get(i, 0) + 1
    out = []
    for role in PRODUCTION_ROLES + RIGGING_ROLES + EXPERIENCE_ROLES:
        ids = [o["id"] for o in ctx.role(role)]
        once = all(counts.get(i, 0) == 1 for i in ids)
        out.append((once, "one for one: %s, %d archive objects, each built once" % (role, len(ids))))
    dup = sorted(i for i, n in counts.items() if n > 1)
    out.append((not dup, "every built id once%s" % (": duplicated " + ", ".join(dup[:5]) if dup else "")))
    return out


def _check_fixtures(ctx, prod):
    fx = prod["Fixtures"]
    out = []
    for fam, n in FIXTURE_COUNTS.items():
        got = sum(1 for f in fx if f["Family"] == fam)
        out.append((got == n, "fixtures: %d %s (expected %d)" % (got, fam, n)))
    for fam, groups in GROUP_COUNTS.items():
        for grp, n in groups.items():
            got = sum(1 for f in fx if f["Family"] == fam and f["Group"] == grp)
            out.append((got == n, "fixtures: %d %s %s (expected %d)" % (got, grp, fam, n)))
    ids = [f["Id"] for f in fx]
    out.append((len(ids) == len(set(ids)), "fixture ids unique (%d)" % len(ids)))
    out.append((all(1 <= f["Sector"] <= SECTOR_COUNT for f in fx), "every fixture's Sector in 1..%d" % SECTOR_COUNT))
    known = set(_built_ids(prod)) | {o["id"] for r in (Role.REVEAL,) for o in ctx.role(r)}
    known.add(_stadium_value(ctx, "inner_face_id"))
    bad = sorted({f["Mount"] for f in fx if f["Mount"] not in known})
    out.append((not bad, "every fixture's Mount an existing member%s" % (": " + ", ".join(bad[:5]) if bad else "")))
    refs = [f["Id"] for f in fx if f["Family"] in REFERENCE_FAMILIES and f["Id"] not in known]
    out.append((not refs, "every haze and speaker row names a built member"))
    laser_min = prod["Detail"]["LaserMinZ"]
    low = [f["Id"] for f in fx if f["Family"] == FAMILY["Laser"] and f["Position"]["z"] < laser_min]
    out.append((not low, "every laser lens at or above LaserMinZ %.2f%s" % (laser_min, ": " + ", ".join(low) if low
                                                                               else "")))
    return out


def _check_structure(ctx, prod):
    out = []
    sag = prod["Detail"]["RingSag"]
    for ring in prod["Rig"]["Rings"]:
        s = ring["OuterR"] * (1 - math.cos(math.pi / ring["Segments"]))
        out.append((s <= sag, "%s: %d segments sag %.3f (limit %.3f)" % (ring["Id"], ring["Segments"], s, sag)))
    pitch = prod["Detail"]["ClimbPitch"]
    comps = prod["Compounds"]

    def worst_pitch(c):
        zs = sorted(r["A"][2] for r in c["Pylon"]["Ladder"]["Rungs"])
        return max(b - a for a, b in zip(zs, zs[1:]))

    out.append(_every(comps, lambda c: worst_pitch(c) <= pitch, "every ladder's rung pitch (at most %.2f) within "
                      "ClimbPitch %.2f" % (max(worst_pitch(c) for c in comps), pitch)))
    fence_h = {p["metadata"]["tower_index"]: ctx.studs(p["metadata"]["fence_height_m"]) for p in _plinths(ctx)}
    out.append(_every(comps, lambda c: 0 < c["Gate"]["Width"] <= c["Gate"]["Gap"]
                      and 0 < c["Gate"]["Height"] <= fence_h[c["Index"]],
                      "every gate fits its gap (%.2f in %.2f)" % (comps[0]["Gate"]["Width"], comps[0]["Gate"]["Gap"])))
    for key, n in PYLON_COUNTS.items():
        out.append(_every(comps, lambda c, key=key, n=n: len(_pylon_list(c["Pylon"], key)) == n,
                          "every pylon has %d %s" % (n, key)))
    out += _check_rig(ctx, prod)
    out += _check_risers(prod)
    return out


def _pylon_list(pylon, key):
    if key in ("Stiles", "Rungs"):
        return pylon["Ladder"][key]
    if key == "Modules":
        return pylon["Array"]["Modules"]
    return pylon[key]


def _check_rig(ctx, prod):
    out = []
    rig = prod["Rig"]
    top = ctx.z(_stadium_value(ctx, "drum_top"))
    low = min(min(b["A"][2], b["B"][2]) - b["H"] / 2 for t in rig["Trusses"] for b in t["Chords"])
    out.append((low > top, "radial trusses' lowest chord %.1f clears the drum top %.1f" % (low, top)))
    fc = prod["Spots"]["Floor"]["Centre"]
    fin = ctx.studs(_stadium_value(ctx, "fin_r"))
    inner = min(math.dist(c["C"][:2], fc[:2]) - c["S"][0] / 2 for c in rig["Columns"])
    out.append((inner > fin, "megacolumns' inner faces at r %.1f stand outside the drum's fins %.1f" % (inner, fin)))
    boundaries = {(ARRIVAL_AZIMUTH + k * 360 / SECTOR_COUNT) % 360 for k in range(SECTOR_COUNT)}
    on = all(any(_angle_gap(t["Azimuth"], b) < ANGLE_TOL for b in boundaries) for t in rig["Trusses"])
    out.append((on, "the radial trusses lie on sector boundaries"))
    for key, n in TRUSS_COUNTS.items():
        out.append((all(len(t[key]) == n for t in rig["Trusses"]), "every radial truss has %d %s" % (n, key)))
    out.append((len(rig["Pa"]) == len(ctx.role(Role.PA_HANGER))
                and all(len(h["Modules"]) == PA_MODULES for h in rig["Pa"]), "central PA: hangs of %d modules"
                % PA_MODULES))
    return out


def _corners(box):
    """A box's plan corners."""
    c, s = box["C"], box["S"]
    ux, uy = _unit(box["Yaw"])
    return [(c[0] + a * s[0] / 2 * ux - b * s[1] / 2 * uy, c[1] + a * s[0] / 2 * uy + b * s[1] / 2 * ux)
            for a, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))]


def _inside(points, box, tol=FIT_TOL):
    return all(abs(a) <= box["S"][0] / 2 + tol and abs(b) <= box["S"][1] / 2 + tol
               for a, b in (_local(box["C"], box["Yaw"], p) for p in points))


def _overlap(a, b, tol=FIT_TOL):
    """Two plan boxes' footprints overlap (separating axes)."""
    for box in (a, b):
        for axis in (box["Yaw"], box["Yaw"] + 90):
            pa = [_local((0, 0), axis, p)[0] for p in _corners(a)]
            pb = [_local((0, 0), axis, p)[0] for p in _corners(b)]
            if max(pa) <= min(pb) + tol or max(pb) <= min(pa) + tol:
                return False
    return True


def _every(compounds, test, message):
    """One (passed, message) for a rule every compound keeps, naming the compounds that break it."""
    bad = [str(c["Index"]) for c in compounds if not test(c)]
    return not bad, message + (": compounds " + ", ".join(bad) if bad else "")


def _aabb_corners(box):
    xs, ys = zip(*_corners(box))
    return [(x, y) for x in (min(xs), max(xs)) for y in (min(ys), max(ys))]


def _check_risers(prod):
    comps = prod["Compounds"]
    fences = prod["Spots"]["Floor"]["Exclusions"]
    return [
        _every(comps, lambda c: _inside(_aabb_corners(c["Riser"]), c["Plinth"]),
               "every riser's plan bounding box inside its plinth"),
        _every(comps, lambda c: _inside(_corners(c["Riser"]), fences[c["Index"] - 1]),
               "every riser's hatch inside its fence"),
        _every(comps, lambda c: not any(_overlap(c["Riser"], cab) for cab in c["Cabinets"]),
               "every riser's hatch clear of its cabinets"),
    ]


def _check_spots(ctx, prod):
    out = []
    spots = prod["Spots"]
    counters = spots["Counters"]
    stations = len(ctx.role(Role.DJ))
    out.append((len(counters) == stations and len(spots["Approach"]) == stations,
                "spots: %d counters and approaches" % len(counters)))
    fc = spots["Floor"]["Centre"]
    angles = [math.degrees(math.atan2(c["Stand"][1] - fc[1], c["Stand"][0] - fc[0])) % 360 for c in counters]
    out.append((angles == sorted(angles), "spots: counters in plan azimuth order"))
    out.append((len(prod["SoundPoints"]) == SOUND_POINT_COUNT, "sound points: %d" % len(prod["SoundPoints"])))
    openings = _stadium_value(ctx, "inner_face_openings")
    washes = [f for f in prod["Fixtures"] if f["Family"] == FAMILY["Wash"]]
    hit = [w["Id"] for w in washes for start, sweep in openings
           if (_plan_azimuth(_tuple(w["Position"]), fc) - ctx.yaw(0) - start) % 360 <= sweep]
    out.append((not hit, "drum washes clear of the inside face's openings"))
    return out


def _plan_azimuth(p, centre):
    return math.degrees(math.atan2(p[1] - centre[1], p[0] - centre[0])) % 360


def checks(ctx, tables):
    prod = _tables(tables)
    out = []
    out += _check_one_for_one(ctx, prod)
    out += _check_fixtures(ctx, prod)
    out += _check_structure(ctx, prod)
    out += _check_spots(ctx, prod)
    missing = sorted({o["material"] for r in PRODUCTION_ROLES + RIGGING_ROLES + EXPERIENCE_ROLES
                      for o in ctx.role(r)} - set(FINISH))
    out.append((not missing, "every archive material has a finish%s" % (": " + ", ".join(missing) if missing else "")))
    palette = set(re.findall(r"^\t([A-Za-z]+) = \{", KIT_PALETTE_LUAU.read_text(), re.M))
    unknown = sorted(v for v in FINISH.values() if not (v.startswith(PALETTE) and v[len(PALETTE):] in palette))
    out.append((not unknown, "every finish is a Kit.Palette entry%s" % (": " + ", ".join(unknown) if unknown else "")))
    held = _placeholders_in_use(ctx)
    out.append((True, "stadium values: %d of %d placeholders until s2's Stadium table%s"
                % (len(held), len(STADIUM_PLACEHOLDER), " (" + ", ".join(held) + ")" if held else "")))
    return out


# ---- client data (SeoulShowPlan.Production) ------------------------------------------------------------------------

def _zone_of(f):
    if f["Group"] == GROUP["Pylon"]:
        return "%s%d" % (ZONE["PylonPrefix"], f["Pylon"])
    return "%s%d" % (ZONE["SectorPrefix"], f["Sector"])


def _client_fixtures(prod):
    fc = prod["Spots"]["Floor"]["Centre"]
    counts = {}
    rows = []
    for f in prod["Fixtures"]:
        counts[f["Family"]] = counts.get(f["Family"], 0) + 1
        key = f["BindingKey"] if "BindingKey" in f else "%s%03d" % (f["Family"], counts[f["Family"]])
        rows.append(dict(Id=f["Id"], Family=f["Family"], Group=f["Group"], Sector=f["Sector"],
                         Station=f["Station"], Pylon=f["Pylon"], Position=f["Position"], Yaw=_r(f["Yaw"] % 360),
                         Tilt=f["Tilt"], Azimuth=_r(_plan_azimuth(_tuple(f["Position"]), fc)), Mount=f["Mount"],
                         BindingKey=key, Zone=_zone_of(f)))
    return rows


def _sector_box(floor, ctx, n):
    """Sector n's floor annulus as a plan box: its corners and every axis crossing inside its arc."""
    width = 360 / SECTOR_COUNT
    hi = ARRIVAL_AZIMUTH - width * (n - 1)
    lo = hi - width
    a0, a1 = ctx.yaw(lo), ctx.yaw(hi)
    angles = [a0, a1] + [q for q in range(-360, 720, 90) if a0 < q < a1]
    c = floor["Centre"]
    pts = [(c[0] + r * math.cos(math.radians(a)), c[1] + r * math.sin(math.radians(a)))
           for a in angles for r in (floor["InnerR"], floor["OuterR"])]
    xs, ys = zip(*pts)
    return (_r((min(xs) + max(xs)) / 2), _r((min(ys) + max(ys)) / 2), c[2]), (_r((max(xs) - min(xs)) / 2),
                                                                              _r((max(ys) - min(ys)) / 2), 0)


def _zones(ctx, prod, rows):
    floor = prod["Spots"]["Floor"]
    c = floor["Centre"]
    out = [dict(Id=ZONE["Floor"], Topology=TOPOLOGY["Surface"], Center=_xyz(c),
                HalfExtents=_xyz((floor["OuterR"], floor["OuterR"], 0)), FocusHeight=FOCUS_AT_CENTRE,
                ParentId=NO_PARENT)]
    for n in range(1, SECTOR_COUNT + 1):
        centre, half = _sector_box(floor, ctx, n)
        out.append(dict(Id="%s%d" % (ZONE["SectorPrefix"], n), Topology=TOPOLOGY["Surface"], Center=_xyz(centre),
                        HalfExtents=_xyz(half), FocusHeight=FOCUS_AT_CENTRE, ParentId=ZONE["Floor"]))
    for comp in prod["Compounds"]:
        out.append(_pylon_zone(comp["Index"], rows, c))
    return out


def _pylon_zone(index, rows, centre):
    """Pylon n's zone: the floor in front of it (toward the stage) that its heads light, up to their height."""
    zone = "%s%d" % (ZONE["PylonPrefix"], index)
    heads = [f for f in rows if f["Zone"] == zone and f["Family"] == FAMILY["Head"]]
    hx, hy, hz = _mean([_tuple(f["Position"]) for f in heads])
    rise = hz - centre[2]
    half = rise * PYLON_ZONE_SPREAD
    d = math.hypot(hx - centre[0], hy - centre[1])
    ix, iy = (centre[0] - hx) / d, (centre[1] - hy) / d
    mid_z = centre[2] + rise / 2
    return dict(Id=zone, Topology=TOPOLOGY["Volume"], Center=_xyz(_v((hx + ix * half, hy + iy * half, mid_z))),
                HalfExtents=_xyz(_v((half, half, rise / 2))), FocusHeight=_r(centre[2] + AVATAR_H - mid_z),
                ParentId=NO_PARENT)


def client(ctx, tables):
    """SeoulShowPlan.Production. Every head's Yaw is its mount yaw in Kit.yaw's convention: mount-local -Z faces
    the stadium centre, so Yaw = Azimuth + 90 (Azimuth the plan angle about the centre, [0, 360)); its rest aim is
    HeadRest and its Tilt (-90 straight down). Ring heads' ringPhase is Azimuth / 360."""
    prod = _tables(tables)
    rows = _client_fixtures(prod)
    pan = PAN_HALF_TURNS * math.pi
    quarter = math.pi / 2
    return dict(
        Names=NAMES, Fixtures=rows, Zones=_zones(ctx, prod, rows),
        HeadLimits=dict(PanMin=-pan, PanMax=pan, TiltMin=-quarter, TiltMax=math.radians(HEAD_TILT_MAX_DEG),
                        PanVelocity=math.radians(PAN_SPEED_DEG), TiltVelocity=math.radians(TILT_SPEED_DEG),
                        PanAcceleration=math.radians(ACCEL_DEG), TiltAcceleration=math.radians(ACCEL_DEG)),
        HeadRest=dict(Pan=0, Tilt=-quarter),
        SoundPoints=prod["SoundPoints"], Spots=prod["Spots"])
