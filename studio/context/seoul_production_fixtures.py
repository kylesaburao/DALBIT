#!/usr/bin/env python3
"""Seoul production fixtures: the stadium's show rig and every fixture model, as part rows (brief 42; the contract
docs/detail-notes/seoul/production.md, the row schema docs/detail-notes/seoul/rows.md). Pure Python 3, stdlib only;
s3's seoul_production.py calls it with its own tables.

API
    rows(rs, tables) -> {"Rig": Models index, "Sensors": Models index, "PartsByFamily": {family: [parts per unit]}}
        rs a seoul_rows.RowWriter; tables the section's Production tables, read only through the adapter below
        (Fixtures, Sensors, Monitors, Names, Detail.LaserMinZ, Finish, Spots.Floor and Mounts). Raises ValueError on
        a row it can't build (an unknown family, a head or LED bar not at rest straight down, a laser below
        LaserMinZ, a monitor under the floor, a repeated binding key, a mount it has no surface for, can't reach or
        has no room under) or on a model whose own parts (rs.parts_in) pass MODEL_PART_CAP.
    hang_reach(family_key, size, tilt) -> how far a hung unit (a "Head" or "Laser", by Names.Family key) of that Size
        (x, y, z) and Tilt reaches above its Position at least: the data side sets a ring unit's Position this far
        under its band's underside, so the unit meets it at its archive size.
    laser_ray(position, yaw, elevation, reach, min_z) -> (unit direction, length)   one built beam: from its lens along
        that plan yaw and elevation, clipped so it never drops below min_z.
    laser_rays(position, yaw, tilt, fan, rise, reach, min_z) -> [(unit direction, length)]   a laser row's built beams.
    standing_rise(size, tilt) -> how far a laser of that Size standing on a top mount (MOUNT_TOP) at that Tilt holds
        its Position over the mount's top: the flange, the base, the arms' reach and the body's tilt about its hubs.
    Mounts (in tables): {mount id: surface}, the surface each fixture's Mount offers, built by the caller from what
        the section builds before the fixtures: {"Kind": MOUNT_UNDERSIDE, "Z": z} (a ring band's underside),
        {"Kind": MOUNT_BOX, "Corners": the member part's 8 plan corners} (a column, a hanger, a cabinet),
        {"Kind": MOUNT_TOP, "Corners": likewise} (a laser post, whose top the unit stands on) or
        {"Kind": MOUNT_FASCIA, "Centre": (x, y), "R": apothem, "Facet": degrees} (the drum's inner fascia, a
        regular polygon of vertical facets with vertices every Facet degrees of plan angle from 0 about Centre, each
        facet's plane Apothem from it).
    MOUNT_PART[(Names.Family key, mount kind)] -> the part name that meets the mount; mount_gap(row, surface) -> how
        far a Parts row (decoded) stands from a surface (0 when it touches or overlaps a box); box_of(corners) -> a
        part's (centre, [(unit axis, half extent)] x 3) from seoul_rows.corners.

What it builds
- Model RIG_MODEL (atomic; the Luau constructor gives it the show's venue attribute and rig tag); under it one model
  per fixture Group
  (named by Names.Group, in GROUP_ORDER, only groups with fixtures); under each, one model per fixture named by its
  BindingKey with FIXTURE_ATTRS. Platform rows (Names.Group.Platform) are s2's geometry and emit nothing.
- Every part carries Meta: the fixture's SourceObjectId (its Id for a house fixture without one), the family, the
  part's role and the fixture's group. Fixtures are unlocked; lights, beams and emitters are built dark.
- Every fixture meets its Mount (MOUNT_PART names the part that does): a hung unit under a ring band reaches its
  underside (a head's clamp, a ring laser's base, an LED bar's hangers) at its row's Size, the clamp or the arms taking
  up any room past hang_reach; a pylon unit carries a wall plate on its column's nearest face and an arm to it; a post
  laser's flange sits on its post's top; a wash's bracket runs out to the fascia; a haze flange sits on its cabinet; a
  speaker module's cabinet holds its hanger.
- Head: a clamp to its ring (or a column bracket for a pylon head), base, pan bearing; model PAN_MODEL (yoke,
  arms, tilt hubs) holding model TILT_MODEL (body, axle, side panels, fins, snout, bezel, lens with "kit:ClubHead" and
  the Core and Glow beams between attachments Origin and End, as Club.headBeams). Pan's and Tilt's PIVOT_ATTR are
  the pan axis (the yoke's top) and the tilt axis (the row's Position). Built at rest straight down; local -Z (the
  frame's forward) faces the stadium centre by the row's mount Yaw.
- Laser: base, yoke arms and hubs, emitter body, fins, lens; attachment Origin at the lens face and Target<n> per beam,
  LASER["BEAMS"] beams fanned over the row's Fan and risen by its Rise above the aim, reaching its Reach, each clipped
  so it never drops below Detail.LaserMinZ. A ring laser hangs (base above), a pylon laser stands, a post laser
  stands on a flange on its post. A lens under LaserMinZ raises unless its row's Set is one of the tables' StageSets
  (optional, none by default: the stage sets the lens-height rule exempts, brief 51 item 70).
- LedBar: housing along Yaw, end caps, hangers, the lens strip underneath with "kit:ClubStrobe" (a surface light).
- Haze: flange, collar, nozzle and outlet on the cabinet top at Position (the cabinet box is the compound's), with a
  "haze" emitter on the outlet.
- Speaker (line and main array modules): cabinet, grille, waveguide, two rigging plates with bolts, at its own box.
- Wash: can, back cap, bezel, lens with "kit:ClubPar", a yoke and a bracket back to the drum's inner fascia.
- Beams take Kit.Detail's transparencies as Club's: a head's Core BEAM_T and Glow BEAM_GLOW_T, a laser's LASER_T.
  Attachments are in a part's own plan axes (rows.md: ox along sx, oy along sy, oz up).
- Model SENSORS_MODEL beside the Rig: one model per sensor (housing, lens, a bracket to the rig) and per monitor
  (housing, lens, a mast on a base plate on the floor), each tagged NON_SHOW_TAG; lenses face the floor's centre.

Run its test from the repo root:
    python3 studio/context/tests/seoul_production_fixtures_test.py
"""
import math
import os
import re

import seoul_rows as sr

# ---------------------------------------------------------------- names
# Names the moving-head runtime reads, mirrored here because Python can't require the Luau tables that own them. The
# show's own names (VenueNames' venue attribute and rig tag) are the Luau constructor's: it applies them to the Rig
# model the section's Show table names.
PIVOT_ATTR = "Pivot"  # BuildNames.Motion.Pivot (studio/build/BuildNames.luau)
PAN_MODEL = "Pan"  # BuildNames' moving-head Pan model (studio/build/BuildNames.luau)
TILT_MODEL = "Tilt"  # BuildNames' moving-head Tilt model (studio/build/BuildNames.luau)

RIG_MODEL = "Rig"
SENSORS_MODEL = "Sensors"
NON_SHOW_TAG = "SeoulNonShow"  # sensors and monitors: built one for one, never show fixtures (d2)

# A fixture model's attributes.
ATTR_ID = "FixtureId"
ATTR_FAMILY = "FixtureFamily"
ATTR_GROUP = "FixtureGroup"
ATTR_SECTOR = "FixtureSector"

# Attachment names (Club.headBeams' Origin and End; a laser's Target<n>).
ATT_ORIGIN = "Origin"
ATT_END = "End"
ATT_TARGET = "Target"

# Meta groups of the non-show units (fixtures use their Family string).
META_SENSOR = "sensor"
META_MONITOR = "monitor"

# Part names, also each part's Meta component.
PART = dict(
    CLAMP="Clamp", BOLT="Bolt", BRACKET="Bracket", BASE="Base", DISPLAY="Display",
    VENT="Vent", BEARING="PanBearing", YOKE="YokeBar", ARM="YokeArm", HUB="TiltHub", BODY="Head", AXLE="Axle",
    PANEL="SidePanel", FIN="Fin", SNOUT="Snout", BEZEL="Bezel", LENS="Lens", EMITTER="Emitter", HOUSING="Housing",
    CAP="EndCap", HANGER="Hanger", FLANGE="Flange", COLLAR="Collar", NOZZLE="Nozzle", OUTLET="Outlet",
    CABINET="Cabinet", GRILLE="Grille", WAVEGUIDE="Waveguide", PLATE="RiggingPlate", CAN="Can", WALL_PLATE="WallPlate",
    MAST="Mast", FOOT="BasePlate",
)

# Kit.Light kinds (light classes "kit:<kind>"), and the faces the lens parts shine from.
LIGHT_HEAD = "ClubHead"
LIGHT_WASH = "ClubPar"
LIGHT_LEDBAR = "ClubStrobe"
FACE_RIGHT = "Right"  # a lens cylinder's axis is its local X, so its Right face shines along the beam (as Club)
FACE_BOTTOM = "Bottom"

# Finish roles: keys into tables["Finish"] (archive material or house detail role -> finish key).
FINISH_BODY = "fixture_body"
FINISH_METAL = "fixture_metal"
FINISH_LENS = "lens"
FINISH_CABLE = "cable"

# ---------------------------------------------------------------- values
MODEL_PART_CAP = 1000  # rows.md: a model is a chunk of at most about 1,000 parts
STRAIGHT_DOWN = -90  # the contract's Tilt for straight down
VERTICAL = 90  # a cyl's pitch with its axis (local X) up
DOWN = -90  # a cyl's pitch with its axis down
ACROSS = 90  # a cyl's yaw added to its frame's to lie along the frame's local y
AXIS_EPS = 1e-12  # a cross product this short is two parallel axes, no separating axis
AT_REST_TOL = 1e-6  # degrees: how far a head's or LED bar's Tilt may sit from STRAIGHT_DOWN
BEAM_EMISSION = 1  # beams emit fully (LightEmission), as Club.headBeams and Club's lasers
BEAM_SEGMENTS = 1  # straight beams

# Head proportions, fractions of the row's Size (sx along the mount yaw, sy across, sz up), and counts.
HEAD = dict(
    CLAMP_H=0.06, CLAMP_L=0.5, CLAMP_W=0.5,  # the ring clamp on the base: its least height, length, width
    BASE_H=0.15, BASE_L=0.7, BASE_W=0.6,
    DISPLAY_W=0.25, DISPLAY_H=0.08, LINE=0.02,  # the base's display and vent, and the side panels' thickness
    BEARING_H=0.06, BEARING_R=0.2,
    YOKE_T=0.06, ARM_W=0.12, ARM_H=0.45, GAP=0.03,
    HUB_T=0.05, HUB_R=0.1,
    BODY_L=0.55, BODY_D=0.5, BODY_H=0.55,
    FINS=4, FIN_T=0.02, FIN_H=0.06,
    SNOUT_R=0.24, SNOUT_H=0.12, BEZEL=0.03, LENS_R=0.18, LENS_T=0.04,
)

# Laser proportions (fractions of Size: sx along the aim, sy across, sz up), the fan and its reach.
LASER = dict(
    LENS_T=0.05, LENS_SIDE=0.4,  # the lens's thickness of the length, its diameter of the width
    BODY_L=0.95,  # the emitter body's share of the length (the lens the rest)
    YOKE_T=0.06, GAP=0.04, HUB_T=0.05, HUB_R=0.15,
    BASE_T=0.12, BASE_L=0.7, FLANGE_T=0.06,  # FLANGE_T: a post laser's flange under its base
    FINS=5, FIN_T=0.03, FIN_H=0.12, FIN_W=0.8,
    BEAMS=5, FAN=40, RISE=10,  # beams; an outward row's degrees across the fan and each beam's rise above the aim
    MAX_REACH=300,  # studs: an outward row's reach where nothing clips it
)

# LED bar proportions (fractions of Size: sx its length along Yaw, sy across, sz up).
LEDBAR = dict(CAP_L=0.06, CAP_GROW=0.1, LENS_T=0.15, LENS_W=0.7, HANGER_L=0.04, HANGER_H=0.3, HANGER_AT=0.3)

# Haze nozzle, studs (the row's Size is the cabinet's; the nozzle is the house's).
HAZE = dict(FLANGE_S=1.2, FLANGE_T=0.1, COLLAR_R=0.35, COLLAR_H=0.4, NOZZLE_L=1.2, NOZZLE_R=0.25, OUTLET_T=0.1,
            OUTLET_R=0.32)

# Speaker module proportions (fractions of Size: sx across the face, sy depth along the aim, sz up).
SPEAKER = dict(GRILLE_T=0.04, SEAM_W=0.03, WAVEGUIDE_H=0.2, WAVEGUIDE_W=0.8, WAVEGUIDE_T=0.03,
               PLATE_T=0.04, PLATE_L=0.5, PLATE_H=0.6, BOLT_R=0.04, BOLT_L=0.03)

# Wash proportions (fractions of Size: sx the can's length along the aim, sy and sz its diameter), the bracket studs.
WASH = dict(CAN_L=0.7, CAP_L=0.12, CAP_R=0.8, BEZEL_R=0.08, LENS_T=0.06, BEZEL_T=0.06,
            YOKE_T=0.08, GAP=0.05, HUB_T=0.06, HUB_R=0.25)

# A wall bracket (a wash's to the fascia, a pylon unit's to its column), studs: the arm's square section, the wall
# plate's thickness and side, its two bolts.
BRACKET = dict(ARM_W=0.3, PLATE_T=0.15, PLATE_S=1.2, BOLT_R=0.08, BOLT_L=0.1)

# Mount surfaces (the Mounts table's kinds) and the fitting rule.
MOUNT_UNDERSIDE = "underside"
MOUNT_BOX = "box"
MOUNT_FASCIA = "fascia"
MOUNT_TOP = "top"
# The part that meets each family's mount, by (Names.Family key, mount kind): the check's reading of "touches".
MOUNT_PART = {
    ("Head", MOUNT_UNDERSIDE): PART["CLAMP"], ("Head", MOUNT_BOX): PART["WALL_PLATE"],
    ("Laser", MOUNT_UNDERSIDE): PART["BASE"], ("Laser", MOUNT_BOX): PART["WALL_PLATE"],
    ("Laser", MOUNT_TOP): PART["FLANGE"],
    ("LedBar", MOUNT_UNDERSIDE): PART["HANGER"], ("Haze", MOUNT_BOX): PART["FLANGE"],
    ("Speaker", MOUNT_BOX): PART["CABINET"], ("Wash", MOUNT_FASCIA): PART["WALL_PLATE"],
}

# Sensors and monitors, studs (their rows are points).
SENSOR = dict(BOX=(1.0, 0.8, 0.8), LENS_R=0.3, LENS_T=0.08, BRACKET=(0.6, 0.6, 0.3))
MONITOR = dict(BOX=(1.4, 1.0, 1.0), LENS_R=0.3, LENS_T=0.08, MAST_R=0.15, COLLAR_R=0.3, COLLAR_H=0.2,
               FOOT=(1.2, 1.2, 0.1))

# Values Kit owns, read from studio/build/Kit.luau (Python can't require it).
KIT_LUAU = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir, "build", "Kit.luau")
KIT_BEAM_CORE_W = "BEAM_CORE_W"  # Kit.Detail: a head beam's width at the lens over the lens's diameter
KIT_BEAM_GLOW_W = "BEAM_GLOW_W"  # Kit.Detail: the glow beam's width over the core's
KIT_BEAM_T = "BEAM_T"  # Kit.Detail: a head beam's core transparency
KIT_BEAM_GLOW_T = "BEAM_GLOW_T"  # Kit.Detail: its glow's transparency
KIT_LASER_WIDTH = "LASER_WIDTH"  # Kit.Detail: a laser beam's width
KIT_LASER_T = "LASER_T"  # Kit.Detail: a laser beam's transparency
KIT_ANGLE = "Angle"
KIT_RANGE = "Range"
KIT_NO_SHADOWS = "Shadows = false"


def _kit_text():
    with open(KIT_LUAU, encoding="utf-8") as f:
        return f.read()


def _kit_detail(text, name):
    m = re.search(r"^Kit\.Detail = \{.*?^\t%s = (-?[0-9.]+)," % re.escape(name), text, re.M | re.S)
    if m is None:
        raise ValueError("seoul_production_fixtures: Kit.Detail.%s not found in %s" % (name, KIT_LUAU))
    return float(m.group(1))


def _kit_light(text, kind):
    """(Angle or 0, Range, shadows) of Kit.Light[kind]; Kit.light leaves Shadows on unless the spec turns it off."""
    m = re.search(r"^Kit\.Light = \{.*?^\t%s = \{([^}]*)\}" % re.escape(kind), text, re.M | re.S)
    if m is None:
        raise ValueError("seoul_production_fixtures: Kit.Light.%s not found in %s" % (kind, KIT_LUAU))
    spec = m.group(1)
    def number(field):
        n = re.search(r"\b%s = ([0-9.]+)" % field, spec)
        return 0.0 if n is None else float(n.group(1))
    return number(KIT_ANGLE), number(KIT_RANGE), KIT_NO_SHADOWS not in spec


# ---------------------------------------------------------------- the adapter (every read of the tables)
FAMILY_KEYS = ("Head", "Laser", "LedBar", "Haze", "Speaker", "Wash", "Reveal")  # Names.Family's keys (the contract)
GROUP_ORDER = ("Ring", "Pylon", "Drum")  # Names.Group's keys that build here, in model order
GROUP_SKIPPED = "Platform"  # Names.Group's key whose rows s2 builds


def _vec(v):
    """A fixture row's Position or Size: an {x, y, z} dict (the manifest's PlanVec)."""
    return (float(v["x"]), float(v["y"]), float(v["z"]))


def _pt(p):
    """A server-side point (Sensors, Monitors, Spots.Floor.Centre): an (x, y, z) tuple."""
    x, y, z = p
    return (float(x), float(y), float(z))


class _Row:
    """One fixture row, as the contract's Fixtures list gives it, with its mount's surface."""

    def __init__(self, f, mounts):
        self.id = f["Id"]
        source = f.get("SourceObjectId")
        self.source = source if source is not None and source != "" else self.id
        self.family = f["Family"]
        self.group = f["Group"]
        self.sector = f["Sector"]
        self.position = _vec(f["Position"])
        self.yaw = float(f["Yaw"])
        self.tilt = float(f["Tilt"])
        self.size = _vec(f["Size"])
        self.mount = f["Mount"]
        self.key = f["BindingKey"]
        self.fan, self.rise, self.reach = f.get("Fan"), f.get("Rise"), f.get("Reach")  # a laser's; the others hold none
        self.set = f.get("Set")  # a new laser set's row's (brief 51); the others hold none
        self.surface = mounts.get(self.mount)


class _Point:
    """One sensor or monitor row: {Id, Position}."""

    def __init__(self, p):
        self.id = p["Id"]
        self.position = _pt(p["Position"])


class _Data:
    def __init__(self, tables, kit):
        self.kit = kit
        names = tables["Names"]
        self.family = {k: names["Family"][k] for k in FAMILY_KEYS}
        self.family_key = {v: k for k, v in self.family.items()}
        self.group = {k: names["Group"][k] for k in GROUP_ORDER + (GROUP_SKIPPED,)}
        self.fixtures = [_Row(f, tables["Mounts"]) for f in tables["Fixtures"]]
        self.sensors = [_Point(p) for p in tables["Sensors"]]
        self.monitors = [_Point(p) for p in tables["Monitors"]]
        self.laser_min_z = float(tables["Detail"]["LaserMinZ"])
        self.stage_sets = frozenset(tables.get("StageSets", ()))
        self.finish = {k: tables["Finish"][k] for k in (FINISH_BODY, FINISH_METAL, FINISH_LENS, FINISH_CABLE)}
        floor = tables["Spots"]["Floor"]
        self.floor_z = float(floor["Z"])
        self.centre = _pt(floor["Centre"])


# ---------------------------------------------------------------- frames (rows.md "The exact transform")
def _rot_x(v, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (v[0], v[1] * c - v[2] * s, v[1] * s + v[2] * c)


def _rot_y(v, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (v[0] * c + v[2] * s, v[1], -v[0] * s + v[2] * c)


def _rot_z(v, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (v[0] * c - v[1] * s, v[0] * s + v[1] * c, v[2])


def _to_part(plan_vec, yaw, pitch, roll):
    """A plan vector into part space (X along sx, Y up, Z along sy) of a part turned yaw, pitch, roll."""
    w = (plan_vec[0], plan_vec[2], -plan_vec[1])
    return _rot_x(_rot_z(_rot_y(w, -yaw), -pitch), -roll)


class _Frame:
    """A local frame at a plan origin turned yaw, pitch, roll as a part row is: point(a, b, c) takes a along the
    frame's x, b along its plan-local y (forward for a head: local -Z) and c up, and returns plan (x, y, z)."""

    def __init__(self, origin, yaw, pitch=0.0, roll=0.0):
        self.origin, self.yaw, self.pitch, self.roll = origin, yaw, pitch, roll

    def point(self, a, b, c):
        w = _rot_y(_rot_z(_rot_x((a, c, -b), self.roll), self.pitch), self.yaw)
        return (self.origin[0] + w[0], self.origin[1] - w[2], self.origin[2] + w[1])

    def angles(self):
        return (self.yaw, self.pitch, self.roll)


def _dir(yaw, elevation):
    """A plan unit vector at plan yaw and elevation (degrees)."""
    ce = math.cos(math.radians(elevation))
    return (ce * math.cos(math.radians(yaw)), ce * math.sin(math.radians(yaw)), math.sin(math.radians(elevation)))


def _sub(p, q):
    return (p[0] - q[0], p[1] - q[1], p[2] - q[2])


def _dot(p, q):
    return p[0] * q[0] + p[1] * q[1] + p[2] * q[2]


def _along(p, d, k):
    return (p[0] + k * d[0], p[1] + k * d[1], p[2] + k * d[2])


def _unit(v):
    n = math.sqrt(_dot(v, v))
    return (v[0] / n, v[1] / n, v[2] / n)


def _cross(p, q):
    return (p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0])


# seoul_rows.corners lists a box's corners with local X in the slowest place, local Z (plan-local y) in the fastest:
# these corner pairs span its three edges.
EDGE_X, EDGE_UP, EDGE_Y = (0, 4), (0, 2), (0, 1)
BOX_CORNERS = 8


def box_of(corners):
    """A part's (centre, [(unit axis, half extent)] for local x, up and plan-local y) from its seoul_rows.corners."""
    n = len(corners)
    if n != BOX_CORNERS:
        raise ValueError("seoul_production_fixtures: box_of takes a box's %d corners, got %d" % (BOX_CORNERS, n))
    centre = tuple(sum(p[i] for p in corners) / n for i in range(3))
    axes = []
    for a, b in (EDGE_X, EDGE_UP, EDGE_Y):
        edge = _sub(corners[b], corners[a])
        axes.append((_unit(edge), math.sqrt(_dot(edge, edge)) / 2))
    return centre, axes


def _separation(a, b):
    """The largest gap between two point sets' projections over the separating axes of two boxes: 0 or less when
    they touch or overlap (the separating-axis test)."""
    ua = [u for u, _ in box_of(a)[1]]
    ub = [u for u, _ in box_of(b)[1]]
    axes = ua + ub + [_cross(p, q) for p in ua for q in ub]
    gap = -math.inf
    for axis in axes:
        if _dot(axis, axis) <= AXIS_EPS:
            continue
        pa, pb = [_dot(p, axis) for p in a], [_dot(p, axis) for p in b]
        gap = max(gap, (max(min(pb) - max(pa), min(pa) - max(pb))) / math.sqrt(_dot(axis, axis)))
    return gap


def _facet_normal(surface, p):
    """The outward plan normal of the fascia facet that point p faces: the mid-angle of its Facet-degree step."""
    cx, cy = surface["Centre"]
    step = surface["Facet"]
    a = math.degrees(math.atan2(p[1] - cy, p[0] - cx))
    mid = math.radians((math.floor(a / step) + 0.5) * step)
    return (math.cos(mid), math.sin(mid))


def mount_gap(row, surface):
    """How far a decoded Parts row stands from a mount surface (the Mounts table's kinds): a box by the separating
    axes (0 when touching or overlapping), an underside by the row's top against its z, a fascia by the row's
    outermost reach along the normal of the facet its centre faces against the facet's plane, a top by the larger of
    the separating axes' gap and the row's underside against the box's top (0 only when it sits on the top)."""
    pts = sr.corners(row)
    kind = surface["Kind"]
    if kind == MOUNT_BOX:
        return max(0.0, _separation(pts, surface["Corners"]))
    if kind == MOUNT_TOP:
        top = max(p[2] for p in surface["Corners"])
        return max(0.0, _separation(pts, surface["Corners"]), abs(min(p[2] for p in pts) - top))
    if kind == MOUNT_UNDERSIDE:
        return abs(max(p[2] for p in pts) - surface["Z"])
    if kind == MOUNT_FASCIA:
        c = box_of(pts)[0]
        n = _facet_normal(surface, c)
        cx, cy = surface["Centre"]
        return abs(max((p[0] - cx) * n[0] + (p[1] - cy) * n[1] for p in pts) - surface["R"])
    raise ValueError("seoul_production_fixtures: mount kind %r isn't one of %s"
                     % (kind, (MOUNT_UNDERSIDE, MOUNT_BOX, MOUNT_FASCIA, MOUNT_TOP)))


def _spread(lo, hi, n):
    """n centres evenly across [lo, hi], inset by half a step (Props.spread)."""
    step = (hi - lo) / n
    return [lo + step * (i + 0.5) for i in range(n)]


# ---------------------------------------------------------------- the part writer for one unit
class _Unit:
    """Parts of one fixture or non-show unit: every part named by its role and carrying the unit's Meta."""

    def __init__(self, rs, data, source, group, placement):
        self.rs, self.data, self.source, self.group, self.placement = rs, data, source, group, placement

    def put(self, shape, role, model, pos, size, angles, finish, flags=""):
        meta = self.rs.meta(self.source, self.group, role, self.placement)
        add = {sr.SHAPE_BOX: self.rs.box, sr.SHAPE_CYL: self.rs.cyl}[shape]
        p = add(pos[0], pos[1], pos[2], size[0], size[1], size[2], angles[0], angles[1], angles[2],
                finish=self.data.finish[finish], meta=meta, flags=flags, model=model)
        self.rs.name(p, role)
        return p

    def box(self, role, model, f, a, b, c, size, finish, flags=""):
        return self.put(sr.SHAPE_BOX, role, model, f.point(a, b, c), size, f.angles(), finish, flags)

    def rod(self, role, model, f, a, b, c, length, r, finish, flags=""):
        """A cyl along the frame's x."""
        return self.put(sr.SHAPE_CYL, role, model, f.point(a, b, c), (length, 2 * r, 2 * r), f.angles(), finish,
                        flags)

    def rod_across(self, role, model, f, a, b, c, length, r, finish, flags=""):
        """A cyl along the frame's plan-local y (frame yaw-only)."""
        return self.put(sr.SHAPE_CYL, role, model, f.point(a, b, c), (length, 2 * r, 2 * r),
                        (f.yaw + ACROSS, 0.0, 0.0), finish, flags)

    def member(self, role, model, a, b, w, finish, flags=""):
        """A square bar w across from plan point a to plan point b."""
        meta = self.rs.meta(self.source, self.group, role, self.placement)
        p = self.rs.member(a[0], a[1], a[2], b[0], b[1], b[2], w, w, finish=self.data.finish[finish], meta=meta,
                           flags=flags, model=model)
        self.rs.name(p, role)
        return p

    def post(self, role, model, f, a, b, c, height, r, finish, flags="", pitch=VERTICAL):
        """A vertical cyl (frame yaw-only), its axis up (or down for a lens: pitch DOWN)."""
        return self.put(sr.SHAPE_CYL, role, model, f.point(a, b, c), (height, 2 * r, 2 * r), (f.yaw, pitch, 0.0),
                        finish, flags)


# ---------------------------------------------------------------- mounts
def _surface(row, kinds):
    """The row's mount surface from Mounts, which must be one of kinds."""
    s = row.surface
    if s is None:
        raise ValueError("seoul_production_fixtures: %s's Mount %s has no surface in Mounts" % (row.id, row.mount))
    if s["Kind"] not in kinds:
        raise ValueError("seoul_production_fixtures: %s's Mount %s is a %s, not one of %s"
                         % (row.id, row.mount, s["Kind"], kinds))
    return s


def _room(row, room, need):
    """Raises unless a hung unit's `need` (its hang_reach) fits the `room` between its origin and its band."""
    if need > room:
        raise ValueError("seoul_production_fixtures: %s needs %.3f under its mount %s and has %.3f: its Position sits "
                         "too high" % (row.id, need, row.mount, room))


def _clamp(v, lim):
    return max(-lim, min(lim, v))


def _wall_bracket(u, m, start, surface):
    """A wall plate on the mount box's face nearest start (its back on the face, kept inside the face's edges), two
    bolts and an arm from the plate's front to start."""
    b = BRACKET
    ps, pt = b["PLATE_S"], b["PLATE_T"]
    c, axes = box_of(surface["Corners"])
    up = max(axes, key=lambda a: abs(a[0][2]))
    flat = [a for a in axes if a is not up]
    rel = _sub(start, c)
    sign, face = max(((s, a) for a in flat for s in (-1, 1)), key=lambda f: f[0] * _dot(rel, f[1][0]) - f[1][1])
    n = tuple(sign * v for v in face[0])
    if _dot(rel, n) <= face[1]:
        raise ValueError("seoul_production_fixtures: %s's mount point lies inside its mount" % (u.source,))
    side = next(a for a in flat if a is not face)
    q = _along(c, n, face[1])
    q = _along(q, side[0], _clamp(_dot(rel, side[0]), max(0.0, side[1] - ps / 2)))
    q = _along(q, up[0], _clamp(_dot(rel, up[0]), max(0.0, up[1] - ps / 2)))
    g = _Frame(q, math.degrees(math.atan2(n[1], n[0])))
    u.box(PART["WALL_PLATE"], m, g, pt / 2, 0, 0, (pt, ps, ps), FINISH_METAL)
    for k in (-1, 1):
        u.rod(PART["BOLT"], m, g, pt + b["BOLT_L"] / 2, k * ps / 3, 0, b["BOLT_L"], b["BOLT_R"], FINISH_CABLE,
              sr.FLAG_DECOR)
    front = g.point(pt, 0, 0)
    if math.dist(front, start) > 0:
        u.member(PART["BRACKET"], m, front, start, b["ARM_W"], FINISH_METAL)


# ---------------------------------------------------------------- families
HUNG_HEAD, HUNG_LASER = "Head", "Laser"  # the Names.Family keys hang_reach knows


def hang_reach(family_key, size, tilt):
    """The module docstring's hang_reach: a head's base top plus its least clamp; a laser's body centre plus its
    arms' least reach and its base."""
    if family_key == HUNG_HEAD:
        return _head_heights(*size)[3] + HEAD["CLAMP_H"] * size[2]
    if family_key == HUNG_LASER:
        lt, bl, swing, bt = _laser_sizes(size)
        return _Frame((0.0, 0.0, 0.0), 0.0, tilt).point(-lt - bl / 2, 0, 0)[2] + swing + bt
    raise ValueError("seoul_production_fixtures: hang_reach knows %s, not %r" % ((HUNG_HEAD, HUNG_LASER), family_key))


def _head_beams(rs, lens, lt, lens_r, kit, colour):
    angle, reach, _ = kit["head"]
    origin = rs.attach(lens, ATT_ORIGIN, lt / 2, 0, 0)
    stop = rs.attach(lens, ATT_END, lt / 2 + reach, 0, 0)
    w0 = 2 * lens_r * kit["core_w"]
    w1 = w0 + 2 * reach * math.tan(math.radians(angle) / 2)
    for scale, t in ((1.0, kit["core_t"]), (kit["glow_w"], kit["glow_t"])):  # Core, then Glow (Club.headBeams')
        rs.beam(lens, origin, lens, stop, w0 * scale, w1 * scale, BEAM_EMISSION, BEAM_SEGMENTS, True, False, colour,
                t)


def _head_heights(sx, sy, sz):
    """A head's heights above its tilt axis: (the yoke's underside, the pan bearing's foot, the base's foot and
    its top)."""
    h = HEAD
    z_arm = h["ARM_H"] * sz - h["ARM_W"] * sy / 2
    z_pan = z_arm + h["YOKE_T"] * sz
    z_base = z_pan + h["BEARING_H"] * sz
    return z_arm, z_pan, z_base, z_base + h["BASE_H"] * sz


def _head(u, m, row, kit):
    """A head; under a ring its clamp rises from the base to the band's underside, on a column a wall bracket."""
    if abs(row.tilt - STRAIGHT_DOWN) > AT_REST_TOL:
        raise ValueError("seoul_production_fixtures: head %s has Tilt %r, not straight down (%d)"
                         % (row.id, row.tilt, STRAIGHT_DOWN))
    rs, h = u.rs, HEAD
    surface = _surface(row, (MOUNT_UNDERSIDE, MOUNT_BOX))
    hung = surface["Kind"] == MOUNT_UNDERSIDE
    room = surface["Z"] - row.position[2] if hung else 0.0
    if hung:
        _room(row, room, hang_reach(HUNG_HEAD, row.size, row.tilt))
    sx, sy, sz = row.size
    f = _Frame(row.position, row.yaw)
    aw, yt = h["ARM_W"] * sy, h["YOKE_T"] * sz
    z_arm, z_pan, z_base, z_top = _head_heights(sx, sy, sz)
    bh = z_top - z_base
    if hung:
        ch = room - z_top
        u.box(PART["CLAMP"], m, f, 0, 0, z_top + ch / 2, (h["CLAMP_L"] * sx, h["CLAMP_W"] * sy, ch), FINISH_METAL)
    else:
        _wall_bracket(u, m, f.point(0, 0, z_base + bh / 2), surface)
    u.box(PART["BASE"], m, f, 0, 0, z_base + bh / 2, (h["BASE_L"] * sx, h["BASE_W"] * sy, bh), FINISH_BODY)
    line = h["LINE"] * sy
    u.box(PART["DISPLAY"], m, f, 0, h["BASE_W"] * sy / 2 + line / 2, z_base + bh / 2,
          (h["DISPLAY_W"] * sx, line, h["DISPLAY_H"] * sz), FINISH_LENS, sr.FLAG_DECOR)
    u.box(PART["VENT"], m, f, 0, -h["BASE_W"] * sy / 2 - line / 2, z_base + bh / 2,
          (h["BASE_L"] * sx / 2, line, bh / 2), FINISH_METAL, sr.FLAG_DECOR)
    u.post(PART["BEARING"], m, f, 0, 0, z_pan + h["BEARING_H"] * sz / 2, h["BEARING_H"] * sz, h["BEARING_R"] * sx,
           FINISH_METAL)
    x, y, z = row.position
    pan = rs.model(PAN_MODEL, parent=m, stream=sr.STREAM_DEFAULT, pivot_attr=PIVOT_ATTR,
                   pivot=[x, y, z + z_pan, row.yaw, 0, 0])
    bl = h["BODY_L"] * sx
    arm_a = bl / 2 + h["GAP"] * sx + yt / 2
    u.box(PART["YOKE"], pan, f, 0, 0, z_arm + yt / 2, (2 * arm_a + yt, aw, yt), FINISH_BODY)
    ah = h["ARM_H"] * sz
    for s in (-1, 1):
        u.box(PART["ARM"], pan, f, s * arm_a, 0, z_arm - ah / 2, (yt, aw, ah), FINISH_BODY)
        u.rod(PART["HUB"], pan, f, s * (arm_a + yt / 2 + h["HUB_T"] * sx / 2), 0, 0, h["HUB_T"] * sx,
              h["HUB_R"] * sz, FINISH_METAL)
    tilt = rs.model(TILT_MODEL, parent=pan, stream=sr.STREAM_DEFAULT, pivot_attr=PIVOT_ATTR,
                    pivot=[x, y, z, row.yaw, 0, 0])
    _head_body(u, tilt, f, (sx, sy, sz), kit)
    return [m, pan, tilt]


def _head_body(u, tilt, f, size, kit):
    """The tilting body: the head, its axle, side panels, fins, snout, bezel and lens with its light and beams."""
    rs, h = u.rs, HEAD
    sx, sy, sz = size
    bl, bd, bhh = h["BODY_L"] * sx, h["BODY_D"] * sy, h["BODY_H"] * sz
    line = h["LINE"] * sy
    u.box(PART["BODY"], tilt, f, 0, 0, 0, (bl, bd, bhh), FINISH_BODY)
    u.rod(PART["AXLE"], tilt, f, 0, 0, 0, bl + 2 * h["GAP"] * sx, h["HUB_R"] * sz / 2, FINISH_METAL)
    for s in (-1, 1):
        u.box(PART["PANEL"], tilt, f, 0, s * (bd / 2 + line / 2), 0, (bl - 2 * h["GAP"] * sx, line, bhh / 2),
              FINISH_METAL, sr.FLAG_DECOR)
    for a in _spread(-bl / 2, bl / 2, h["FINS"]):
        u.box(PART["FIN"], tilt, f, a, 0, bhh / 2 + h["FIN_H"] * sz / 2, (h["FIN_T"] * sx, bd, h["FIN_H"] * sz),
              FINISH_METAL, sr.FLAG_DECOR)
    z_snout = -bhh / 2
    sh, snr = h["SNOUT_H"] * sz, h["SNOUT_R"] * sx
    u.post(PART["SNOUT"], tilt, f, 0, 0, z_snout - sh / 2, sh, snr, FINISH_BODY)
    z_nose, lt = z_snout - sh, h["LENS_T"] * sz
    u.post(PART["BEZEL"], tilt, f, 0, 0, z_nose + lt / 2, lt, snr + h["BEZEL"] * sx, FINISH_BODY)
    lens_r = h["LENS_R"] * sx
    lens = u.post(PART["LENS"], tilt, f, 0, 0, z_nose - lt / 2, lt, lens_r, FINISH_LENS, sr.FLAG_DECOR, pitch=DOWN)
    rs.light(lens, sr.LIGHT_KIT + LIGHT_HEAD, FACE_RIGHT, 0, 0, 0, "", kit["head"][2], False)
    _head_beams(rs, lens, lt, lens_r, kit, u.data.finish[FINISH_LENS])


def laser_ray(position, yaw, elevation, reach, min_z):
    """The module docstring's laser_ray."""
    d = _dir(yaw, elevation)
    if d[2] < 0:
        reach = min(reach, (position[2] - min_z) / -d[2])
    return d, reach


def laser_rays(position, yaw, tilt, fan, rise, reach, min_z):
    """The module docstring's laser_rays."""
    n = LASER["BEAMS"]
    return [laser_ray(position, yaw + (-fan / 2 + (fan * i / (n - 1) if n > 1 else fan / 2)), tilt + rise, reach, min_z)
            for i in range(n)]


def _laser_targets(rs, lens, row, lens_pos, lt, data):
    """Origin at the lens face and LASER["BEAMS"] targets on the row's Fan, Rise and Reach, each beam clipped at
    LaserMinZ. Attachment offsets are in the lens's own plan axes (rows.md): along sx, along sy, up."""
    if row.fan is None or row.rise is None or row.reach is None:
        raise ValueError("seoul_production_fixtures: laser %s has no Fan, Rise or Reach" % (row.id,))
    if row.position[2] < data.laser_min_z and row.set not in data.stage_sets:
        raise ValueError("seoul_production_fixtures: laser %s's lens z %r is under LaserMinZ %r"
                         % (row.id, row.position[2], data.laser_min_z))
    angles = (row.yaw, row.tilt, 0.0)
    origin = rs.attach(lens, ATT_ORIGIN, lt / 2, 0, 0)
    width = data.kit["laser_w"]
    rays = laser_rays(row.position, row.yaw, row.tilt, row.fan, row.rise, row.reach, data.laser_min_z)
    for i, (d, reach) in enumerate(rays):
        rel = tuple(row.position[k] + reach * d[k] - lens_pos[k] for k in range(3))
        px, py, pz = _to_part(rel, *angles)  # Roblox part space: X along sx, Y up, Z along sy toward plan -y
        target = rs.attach(lens, "%s%d" % (ATT_TARGET, i + 1), px, -pz, py)
        rs.beam(lens, origin, lens, target, width, width, BEAM_EMISSION, BEAM_SEGMENTS, True, False,
                data.finish[FINISH_LENS], data.kit["laser_t"])


def _laser_sizes(size):
    """A laser's (lens thickness, body length, the arms' least reach from the body's centre, the base's thickness)."""
    l = LASER
    sx, _, sz = size
    lt, bl = l["LENS_T"] * sx, l["BODY_L"] * sx
    swing = math.hypot(bl / 2 + lt, sz / 2) + l["GAP"] * sz  # the body clears the base at any tilt
    return lt, bl, swing, l["BASE_T"] * sz


def standing_rise(size, tilt):
    """The module docstring's standing_rise: the hubs stand the flange, the base and the arms' reach over the top, and
    the Position lies the lens and half the body ahead of the hubs along the tilt."""
    lt, bl, swing, bt = _laser_sizes(size)
    return LASER["FLANGE_T"] * size[2] + bt + swing + (lt + bl / 2) * math.sin(math.radians(tilt))


def _laser_centre(row, size):
    lt, bl, _, _ = _laser_sizes(size)
    return _Frame(row.position, row.yaw, row.tilt).point(-lt - bl / 2, 0, 0)


def _laser(u, m, row):
    """A laser: hung from a ring with its base on the band's underside, standing on a column bracket, or standing on
    a flange on a post's top."""
    rs, l = u.rs, LASER
    surface = _surface(row, (MOUNT_UNDERSIDE, MOUNT_BOX, MOUNT_TOP))
    hung = surface["Kind"] == MOUNT_UNDERSIDE
    if hung:
        _room(row, surface["Z"] - row.position[2], hang_reach(HUNG_LASER, row.size, row.tilt))
    size = row.size
    sx, sy, sz = size
    lt, bl, swing, bt = _laser_sizes(size)
    f = _Frame(row.position, row.yaw, row.tilt)
    centre = _laser_centre(row, size)
    g = _Frame(centre, row.yaw)
    s = 1 if hung else -1  # the base's side of the tilt axis: above a hung laser, below a standing one
    arm = surface["Z"] - centre[2] - bt if hung else swing
    yt, gap = l["YOKE_T"] * sy, l["GAP"] * sy
    arm_b = sy / 2 + gap + yt / 2
    for k in (-1, 1):
        u.box(PART["ARM"], m, g, 0, k * arm_b, s * arm / 2, (l["HUB_R"] * sz * 2, yt, arm), FINISH_BODY)
        u.rod_across(PART["HUB"], m, g, 0, k * (arm_b + yt / 2 + l["HUB_T"] * sy / 2), 0, l["HUB_T"] * sy,
                     l["HUB_R"] * sz, FINISH_METAL)
    base_c = s * (arm + bt / 2)
    u.box(PART["BASE"], m, g, 0, 0, base_c, (l["BASE_L"] * sx, 2 * arm_b + yt, bt), FINISH_BODY)
    if surface["Kind"] == MOUNT_TOP:
        ft = l["FLANGE_T"] * sz
        u.box(PART["FLANGE"], m, g, 0, 0, base_c - bt / 2 - ft / 2, (l["BASE_L"] * sx, 2 * arm_b + yt, ft),
              FINISH_METAL)
    elif not hung:
        _wall_bracket(u, m, g.point(0, 0, base_c), surface)
    u.box(PART["EMITTER"], m, f, -lt - bl / 2, 0, 0, (bl, sy, sz), FINISH_BODY)
    for a in _spread(-lt - bl, -lt, l["FINS"]):
        fh = l["FIN_H"] * sz
        u.box(PART["FIN"], m, f, a, 0, sz / 2 + fh / 2, (l["FIN_T"] * sx, l["FIN_W"] * sy, fh), FINISH_METAL,
              sr.FLAG_DECOR)
    lens = u.rod(PART["LENS"], m, f, -lt / 2, 0, 0, lt, l["LENS_SIDE"] * sy / 2, FINISH_LENS, sr.FLAG_DECOR)
    _laser_targets(rs, lens, row, f.point(-lt / 2, 0, 0), lt, u.data)
    return [m]


def _ledbar(u, m, row):
    """An LED bar; its hangers rise from the housing to the band's underside."""
    if abs(row.tilt - STRAIGHT_DOWN) > AT_REST_TOL:
        raise ValueError("seoul_production_fixtures: LED bar %s has Tilt %r, not straight down (%d)"
                         % (row.id, row.tilt, STRAIGHT_DOWN))
    b = LEDBAR
    surface = _surface(row, (MOUNT_UNDERSIDE,))
    sx, sy, sz = row.size
    hh = surface["Z"] - row.position[2] - sz / 2
    if hh <= 0:
        raise ValueError("seoul_production_fixtures: LED bar %s's top passes its band's underside %r"
                         % (row.id, surface["Z"]))
    f = _Frame(row.position, row.yaw)
    cap = b["CAP_L"] * sx
    u.box(PART["HOUSING"], m, f, 0, 0, 0, (sx - 2 * cap, sy, sz), FINISH_BODY)
    grow = 1 + b["CAP_GROW"]
    for s in (-1, 1):
        u.box(PART["CAP"], m, f, s * (sx / 2 - cap / 2), 0, 0, (cap, sy * grow, sz * grow), FINISH_METAL)
        u.box(PART["HANGER"], m, f, s * b["HANGER_AT"] * sx, 0, sz / 2 + hh / 2, (b["HANGER_L"] * sx, sy, hh),
              FINISH_METAL)
    lt = b["LENS_T"] * sz
    lens = u.box(PART["LENS"], m, f, 0, 0, -sz / 2 - lt / 2, (sx - 2 * cap, b["LENS_W"] * sy, lt), FINISH_LENS,
                 sr.FLAG_DECOR)
    u.rs.light(lens, sr.LIGHT_KIT + LIGHT_LEDBAR, FACE_BOTTOM, 0, 0, 0, "", u.data.kit["ledbar"][2], False)
    return [m]


def _haze(u, m, row):
    h = HAZE
    f = _Frame(row.position, row.yaw)
    ft, ch = h["FLANGE_T"], h["COLLAR_H"]
    u.box(PART["FLANGE"], m, f, 0, 0, ft / 2, (h["FLANGE_S"], h["FLANGE_S"], ft), FINISH_METAL)
    u.post(PART["COLLAR"], m, f, 0, 0, ft + ch / 2, ch, h["COLLAR_R"], FINISH_METAL)
    top = row.position[0], row.position[1], row.position[2] + ft + ch - h["NOZZLE_R"]
    n = _Frame(top, row.yaw, row.tilt)
    u.rod(PART["NOZZLE"], m, n, h["NOZZLE_L"] / 2, 0, 0, h["NOZZLE_L"], h["NOZZLE_R"], FINISH_BODY)
    outlet = u.rod(PART["OUTLET"], m, n, h["NOZZLE_L"] + h["OUTLET_T"] / 2, 0, 0, h["OUTLET_T"], h["OUTLET_R"],
                   FINISH_METAL)
    u.rs.emitter(outlet, sr.EMITTER_HAZE, False)
    return [m]


def _speaker(u, m, row):
    p = SPEAKER
    sx, sy, sz = row.size  # sx across the face, sy depth along the aim, sz up
    f = _Frame(row.position, row.yaw, row.tilt)
    gt = p["GRILLE_T"] * sy
    u.box(PART["CABINET"], m, f, -gt - (sy - gt) / 2, 0, 0, (sy - gt, sx, sz), FINISH_BODY)
    seam = p["SEAM_W"] * sx
    u.box(PART["GRILLE"], m, f, -gt / 2, 0, 0, (gt, sx - 2 * seam, sz - 2 * seam), FINISH_METAL)
    wt = p["WAVEGUIDE_T"] * sy
    u.box(PART["WAVEGUIDE"], m, f, wt / 2, 0, 0, (wt, p["WAVEGUIDE_W"] * sx, p["WAVEGUIDE_H"] * sz), FINISH_BODY,
          sr.FLAG_DECOR)
    pt, pl, ph = p["PLATE_T"] * sx, p["PLATE_L"] * sy, p["PLATE_H"] * sz
    a_plate = -sy + pl / 2
    for s in (-1, 1):
        b = s * (sx / 2 + pt / 2)
        u.box(PART["PLATE"], m, f, a_plate, b, 0, (pl, pt, ph), FINISH_METAL)
        for k in (-1, 1):
            u.put(sr.SHAPE_CYL, PART["BOLT"], m, f.point(a_plate + k * pl / 4, b + s * (pt / 2 + p["BOLT_L"] * sx / 2),
                                                          k * ph / 4),
                  (p["BOLT_L"] * sx, 2 * p["BOLT_R"] * sz, 2 * p["BOLT_R"] * sz), (row.yaw + ACROSS, 0.0, 0.0),
                  FINISH_CABLE, sr.FLAG_DECOR)
    return [m]


def _fascia_reach(p0, d, surface):
    """How far from p0 along the horizontal unit d the plane of the fascia's facet in front of p0 lies."""
    n = _facet_normal(surface, p0)
    cx, cy = surface["Centre"]
    toward = d[0] * n[0] + d[1] * n[1]
    if toward <= 0:
        return -math.inf
    return (surface["R"] - (p0[0] - cx) * n[0] - (p0[1] - cy) * n[1]) / toward


def _wash(u, m, row):
    """A wash; its bracket runs out to the fascia, the wall plate's back on it."""
    w, b = WASH, BRACKET
    surface = _surface(row, (MOUNT_FASCIA,))
    sx, sy, sz = row.size
    r = min(sy, sz) / 2
    f = _Frame(row.position, row.yaw, row.tilt)
    lt, cl = w["LENS_T"] * sx, w["CAN_L"] * sx
    bt = w["BEZEL_T"] * sx
    lens = u.rod(PART["LENS"], m, f, -lt / 2, 0, 0, lt, r, FINISH_LENS, sr.FLAG_DECOR)
    u.rod(PART["BEZEL"], m, f, -lt - bt / 2, 0, 0, bt, r * (1 + w["BEZEL_R"]), FINISH_METAL)
    u.rod(PART["CAN"], m, f, -lt - bt - cl / 2, 0, 0, cl, r, FINISH_BODY)
    capl = w["CAP_L"] * sx
    u.rod(PART["CAP"], m, f, -lt - bt - cl - capl / 2, 0, 0, capl, r * w["CAP_R"], FINISH_METAL)
    u.rs.light(lens, sr.LIGHT_KIT + LIGHT_WASH, FACE_RIGHT, 0, 0, 0, "", u.data.kit["wash"][2], False)
    centre = f.point(-lt - bt - cl / 2, 0, 0)
    g = _Frame(centre, row.yaw)
    yt, gap = w["YOKE_T"] * sy, w["GAP"] * sy
    arm_b = r * (1 + w["BEZEL_R"]) + gap + yt / 2
    top = max(r, (cl + bt + lt + capl) / 2) + gap  # above the can at any tilt
    for k in (-1, 1):
        u.box(PART["ARM"], m, g, 0, k * arm_b, top / 2, (2 * w["HUB_R"] * sz, yt, top), FINISH_BODY)
        u.rod_across(PART["HUB"], m, g, 0, k * (arm_b + yt / 2 + w["HUB_T"] * sy / 2), 0, w["HUB_T"] * sy,
                     w["HUB_R"] * sz, FINISH_METAL)
    u.box(PART["YOKE"], m, g, 0, 0, top + yt / 2, (2 * w["HUB_R"] * sz, 2 * arm_b + yt, yt), FINISH_BODY)
    zb = top + yt / 2
    p0 = g.point(0, 0, zb)
    pt, ps = b["PLATE_T"], b["PLATE_S"]
    bl = _fascia_reach(p0, _sub(g.point(-1, 0, zb), p0), surface) - pt
    if bl <= 0:
        raise ValueError("seoul_production_fixtures: wash %s's yoke reaches past its fascia %s" % (row.id, row.mount))
    bw = b["ARM_W"]
    u.box(PART["BRACKET"], m, g, -bl / 2, 0, zb, (bl, bw, bw), FINISH_METAL)
    u.box(PART["WALL_PLATE"], m, g, -bl - pt / 2, 0, zb, (pt, ps, ps), FINISH_METAL)
    for k in (-1, 1):
        u.put(sr.SHAPE_CYL, PART["BOLT"], m, g.point(-bl + b["BOLT_L"] / 2, k * ps / 3, zb),
              (b["BOLT_L"], 2 * b["BOLT_R"], 2 * b["BOLT_R"]), (row.yaw, 0.0, 0.0), FINISH_CABLE, sr.FLAG_DECOR)
    return [m]


# ---------------------------------------------------------------- non-show units
def _facing(data, pos):
    """The plan yaw from pos toward the floor's centre."""
    return math.degrees(math.atan2(data.centre[1] - pos[1], data.centre[0] - pos[0]))


def _sensor(u, m, p):
    s = SENSOR
    f = _Frame(p.position, _facing(u.data, p.position))
    bx, by, bz = s["BOX"]
    u.box(PART["HOUSING"], m, f, 0, 0, 0, (bx, by, bz), FINISH_BODY)
    u.rod(PART["LENS"], m, f, bx / 2 + s["LENS_T"] / 2, 0, 0, s["LENS_T"], s["LENS_R"], FINISH_LENS, sr.FLAG_DECOR)
    kx, ky, kz = s["BRACKET"]
    u.box(PART["BRACKET"], m, f, 0, 0, bz / 2 + kz / 2, (kx, ky, kz), FINISH_METAL)


def _monitor(u, m, p):
    s = MONITOR
    f = _Frame(p.position, _facing(u.data, p.position))
    bx, by, bz = s["BOX"]
    rise = p.position[2] - bz / 2 - u.data.floor_z  # the mast's height from the floor to the housing
    fx, fy, fz = s["FOOT"]
    if rise <= fz + s["COLLAR_H"]:
        raise ValueError("seoul_production_fixtures: monitor %s at z %r leaves no mast above the floor (z %r)"
                         % (p.id, p.position[2], u.data.floor_z))
    u.box(PART["HOUSING"], m, f, 0, 0, 0, (bx, by, bz), FINISH_BODY)
    u.rod(PART["LENS"], m, f, bx / 2 + s["LENS_T"] / 2, 0, 0, s["LENS_T"], s["LENS_R"], FINISH_LENS, sr.FLAG_DECOR)
    u.post(PART["COLLAR"], m, f, 0, 0, -bz / 2 - s["COLLAR_H"] / 2, s["COLLAR_H"], s["COLLAR_R"], FINISH_METAL)
    mast = rise - fz - s["COLLAR_H"]
    u.post(PART["MAST"], m, f, 0, 0, -bz / 2 - s["COLLAR_H"] - mast / 2, mast, s["MAST_R"], FINISH_METAL)
    u.box(PART["FOOT"], m, f, 0, 0, -rise + fz / 2 - bz / 2, (fx, fy, fz), FINISH_METAL)


# ---------------------------------------------------------------- the entry point
def _kit():
    text = _kit_text()
    return {
        "core_w": _kit_detail(text, KIT_BEAM_CORE_W),
        "glow_w": _kit_detail(text, KIT_BEAM_GLOW_W),
        "core_t": _kit_detail(text, KIT_BEAM_T),
        "glow_t": _kit_detail(text, KIT_BEAM_GLOW_T),
        "laser_w": _kit_detail(text, KIT_LASER_WIDTH),
        "laser_t": _kit_detail(text, KIT_LASER_T),
        "head": _kit_light(text, LIGHT_HEAD),
        "wash": _kit_light(text, LIGHT_WASH),
        "ledbar": _kit_light(text, LIGHT_LEDBAR),
    }


def _fixture(rs, data, groups, row, kit):
    """The fixture's model and parts; returns its models."""
    fam = data.family
    m = rs.model(row.key, parent=groups[row.group], stream=sr.STREAM_DEFAULT, attrs={
        ATTR_ID: row.id, ATTR_FAMILY: row.family, ATTR_GROUP: row.group, ATTR_SECTOR: row.sector})
    u = _Unit(rs, data, row.source, row.family, row.group)
    if row.family == fam["Head"]:
        return _head(u, m, row, kit)
    if row.family == fam["Laser"]:
        return _laser(u, m, row)
    if row.family == fam["LedBar"]:
        return _ledbar(u, m, row)
    if row.family == fam["Haze"]:
        return _haze(u, m, row)
    if row.family == fam["Speaker"]:
        return _speaker(u, m, row)
    if row.family == fam["Wash"]:
        return _wash(u, m, row)
    raise ValueError("seoul_production_fixtures: fixture %s has family %r, which builds outside the rig"
                     % (row.id, row.family))


def _check_cap(rs, models):
    for m in models:
        n = rs.parts_in(m)
        if n > MODEL_PART_CAP:
            raise ValueError("seoul_production_fixtures: model %d has %d parts, over %d" % (m, n, MODEL_PART_CAP))


def rows(rs, tables):
    kit = _kit()
    data = _Data(tables, kit)
    rig = rs.model(RIG_MODEL)
    built = [r for r in data.fixtures if r.group != data.group[GROUP_SKIPPED]]
    keys = [r.key for r in built]
    if len(set(keys)) != len(keys):
        raise ValueError("seoul_production_fixtures: repeated binding keys %s"
                         % sorted(k for k in set(keys) if keys.count(k) > 1))
    groups = {}
    for k in GROUP_ORDER:
        name = data.group[k]
        if any(r.group == name for r in built):
            groups[name] = rs.model(name, parent=rig, stream=sr.STREAM_DEFAULT)
    models = [rig] + list(groups.values())
    by_family = {}
    for row in built:
        if row.group not in groups:
            raise ValueError("seoul_production_fixtures: fixture %s has group %r, not one of %s"
                             % (row.id, row.group, sorted(groups)))
        before = rs.count()
        models += _fixture(rs, data, groups, row, kit)
        by_family.setdefault(row.family, []).append(rs.count() - before)
    sensors = rs.model(SENSORS_MODEL, stream=sr.STREAM_DEFAULT)
    models.append(sensors)
    for points, build, group in ((data.sensors, _sensor, META_SENSOR), (data.monitors, _monitor, META_MONITOR)):
        for p in points:
            m = rs.model(p.id, parent=sensors, tags=[NON_SHOW_TAG])
            before = rs.count()
            build(_Unit(rs, data, p.id, group, SENSORS_MODEL), m, p)
            by_family.setdefault(group, []).append(rs.count() - before)
            models.append(m)
    _check_cap(rs, models)
    return {"Rig": rig, "Sensors": sensors, "PartsByFamily": by_family}
