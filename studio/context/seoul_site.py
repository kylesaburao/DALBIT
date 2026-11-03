#!/usr/bin/env python3
"""The Seoul 2100 site (brief 42, builder s1's section of seoul_plan.py): the plaza, the grounds and the district's side.

Loaded by seoul_plan.py with runpy (never run on its own). It exposes the section protocol:
    section(ctx) -> dict            SeoulPlan.Site: {District = district(ctx, profile)}, profile from district_plan.py
    checks(ctx, tables) -> list     of (passed, message)
and, for district_plan.py through seoul_plan.district_interface (which runs only load_archive, Ctx and district()):
    district(ctx, profile) -> dict  the district-facing values below, in plan studs

The district-facing block (answers 17, 39 items 1 and 5, 47 and 62 as revised: the user's route A2) is marked below.
Every value is derived from the root (ctx.root, the one placement value), the archive (ctx) and context_plan.py's tower
slots; `profile` is district_plan.py's SITE_PROFILE, the street section the service road copies:
    setback     SETBACK, a tower's least distance from any curb
    half        the service road's half width (one lane each way, as Saebyeok-gil)
    sidewalk    its sidewalks' width (as Saebyeok-gil's)
The values (district(ctx, profile)):
    Boulevard   {y, endX}: Dalbit-daero's centre line (the root's y) and where its paving ends and the entry plaza
                starts, ENTRY_PLAZA_DEPTH short of the drum's west face (the root's x less the stadium's outer radius)
    ServiceRoad {legs, half, sidewalk}: the centre line as axis-aligned points {x, y} from the boulevard: south between
                the Bamboo Prism (context tower BAMBOO_PRISM) and GUST's foundation (GUST_FOUNDATION_ID), midway between
                the prism's slot plus the setback and the half width and the foundation's west edge less the same; to
                the foundation's south edge less the setback, the half width and the sidewalk (the north sidewalk's back
                stands the setback off it); east to the yard's centre x; north to the yard. A dead end at the yard
    Yard        {x0, y0, x1, y1}: the loading yard (answer 47) east of the drum: YARD_DRUM_GAP east of the drum's east
                face, YARD_NEEDLE_CLEAR south of NEEDLE's foundation (NEEDLE_FOUNDATION_ID), YARD_SIZE
    PlateCuts   [{x0, y0, x1, y1}]: the ground plate's cut under the stadium: the drum's bounding square about the root
                (the site paves between the cut and the drum)
Coordinates on whole studs (WHOLE): the centre line's x and the yard rounded, the service road's south y rounded down
(further from the foundation).
"""
import math
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")

# ==================================================================================== the district-facing block
ENTRY_PLAZA_DEPTH = 45        # from the boulevard's paving end to the drum's west face: the extension about 440 east of
                              # Saebyeok-gil (answer 39 item 5)
BAMBOO_PRISM = "ESE-mid"      # context_plan TOWERS: the service road passes east of its slot
GUST_FOUNDATION_ID = "skyscrapers.tower_foundation.002"     # tower B: the service road passes west and south of it
NEEDLE_FOUNDATION_ID = "skyscrapers.tower_foundation.001"   # tower A: the yard stands south of it
STADIUM_RADIUS = "stadium_outer_radius"                     # scene.json constants: the drum's outer radius, metres
FOOTING_ROLE = "portal_footing"                             # the rig's footings at grade
YARD_SIZE = (100, 90)         # the loading yard along plan x and y (a truck's turn and the ramp's head, s5's)
YARD_DRUM_GAP = 50            # from the drum's east face to the yard's west edge
YARD_NEEDLE_CLEAR = 40        # from NEEDLE's foundation to the yard's north edge
PROFILE_KEYS = ("setback", "half", "sidewalk")
APPROVED_EXTENSION = 440      # answer 39 item 5's "about 440 studs east from Saebyeok-gil": reproduced by a check, not
APPROVED_TOLERANCE = 2        # an input
DISTRICT_KEY = "District"     # SeoulPlan.Site's key of this block's values


def whole(v):
    return float(round(v))


def drum_radius(ctx):
    return ctx.studs(ctx.constants[STADIUM_RADIUS])


def tower_slot(name):
    return CP["rect"](next(t for t in CP["TOWERS"] if t["name"] == name))


def boulevard(ctx):
    return dict(y=ctx.root.y, endX=ctx.root.x - drum_radius(ctx) - ENTRY_PLAZA_DEPTH)


def yard(ctx):
    needle = ctx.bounds(ctx.objects[NEEDLE_FOUNDATION_ID])
    x0 = whole(ctx.root.x + drum_radius(ctx) + YARD_DRUM_GAP)
    y1 = whole(needle[1] - YARD_NEEDLE_CLEAR)
    return dict(x0=x0, y0=y1 - YARD_SIZE[1], x1=x0 + YARD_SIZE[0], y1=y1)


def service_road(ctx, profile, bv, yd):
    setback, half, sw = (profile[k] for k in PROFILE_KEYS)
    prism = tower_slot(BAMBOO_PRISM)
    gust = ctx.bounds(ctx.objects[GUST_FOUNDATION_ID])
    x = whole(((prism[2] + setback + half) + (gust[0] - setback - half)) / 2)
    y = float(math.floor(gust[1] - setback - half - sw))
    xy = whole((yd["x0"] + yd["x1"]) / 2)
    legs = [dict(x=x, y=bv["y"]), dict(x=x, y=y), dict(x=xy, y=y), dict(x=xy, y=yd["y0"])]
    return dict(legs=legs, half=half, sidewalk=sw)


def plate_cuts(ctx):
    r = drum_radius(ctx)
    return [dict(x0=ctx.root.x - r, y0=ctx.root.y - r, x1=ctx.root.x + r, y1=ctx.root.y + r)]


def district(ctx, profile):
    """The district-facing values (the module docstring), from the archive and district_plan.py's street profile."""
    missing = [k for k in PROFILE_KEYS if k not in profile]
    if missing:
        raise KeyError(f"seoul_site: the district profile lacks {missing}")
    bv, yd = boulevard(ctx), yard(ctx)
    return dict(Boulevard=bv, ServiceRoad=service_road(ctx, profile, bv, yd), Yard=yd, PlateCuts=plate_cuts(ctx))
# ==================================================================================== end of the district-facing block


def section(ctx):
    return {DISTRICT_KEY: district(ctx, ctx.district()["SITE_PROFILE"])}


# ---------------------------------------------------------------------------------------------------- checks
def seg_dist(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = dx * dx + dy * dy
    t = 0.0 if n == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / n))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy)


def rect_dist(r, p):
    return math.hypot(max(r[0] - p[0], 0, p[0] - r[2]), max(r[1] - p[1], 0, p[1] - r[3]))


def as_rect(d):
    return (d["x0"], d["y0"], d["x1"], d["y1"])


def nearest(ctx, f):
    """(distance, archive id) of the archive outline point nearest by f(point)."""
    return min((f(p), o["id"]) for o in ctx.objects.values() for p in ctx.outline(o))


def check_road(ctx, v, profile):
    road = v["ServiceRoad"]
    reach = road["half"] + road["sidewalk"]
    pts = [(q["x"], q["y"]) for q in road["legs"]]
    out = []
    for a, b in zip(pts, pts[1:]):
        d, oid = nearest(ctx, lambda p, a=a, b=b: seg_dist(p, a, b) - reach)
        out.append((d >= profile["setback"], f"service road leg {a} to {b}: its sidewalks' backs {d:.1f} from the "
                    f"archive ({oid}), at least the setback {profile['setback']}"))
    prism = tower_slot(BAMBOO_PRISM)
    gap = pts[0][0] - road["half"] - prism[2]
    out.append((gap >= profile["setback"], f"service road's west curb {gap:.1f} east of the {BAMBOO_PRISM} slot "
                f"(setback {profile['setback']})"))
    return out


def check_yard(ctx, v):
    yd = as_rect(v["Yard"])
    disc = rect_dist(yd, (ctx.root.x, ctx.root.y)) - drum_radius(ctx)
    out = [(disc > 0, f"the yard {yd} {disc:.1f} outside the stadium's disc (radius {drum_radius(ctx):.0f})")]
    d, oid = nearest(ctx, lambda p: rect_dist(yd, p))
    out.append((d > 0, f"no archive object inside the yard: the nearest, {oid}, {d:.1f} off"))
    feet = [p for o in ctx.role(FOOTING_ROLE) for p in ctx.outline(o)]
    out.append((bool(feet) and min(rect_dist(yd, p) for p in feet) > 0,
                f"the rig's footings ({FOOTING_ROLE}) {min(rect_dist(yd, p) for p in feet):.1f} off the yard"))
    needle = ctx.bounds(ctx.objects[NEEDLE_FOUNDATION_ID])
    out.append((needle[1] - yd[3] >= YARD_NEEDLE_CLEAR,
                f"NEEDLE's foundation {needle[1] - yd[3]:.1f} north of the yard (at least {YARD_NEEDLE_CLEAR})"))
    return out


def check_district(ctx, v):
    """The district's built boulevard meets the entry plaza; the plate cut leaves its streets and walks whole."""
    D = ctx.district()
    bv = D["ST"]["BV"]
    lo, hi = D["BV_CORRIDOR"]           # the boulevard's roadway and sidewalks across y
    paving = max(r[2] for r in D["site_walk_rects"]() if r[1] < hi and r[3] > lo)
    face = ctx.root.x - drum_radius(ctx)
    end = v["Boulevard"]["endX"]
    out = [(abs(paving - end) < 1e-6 and abs(face - end - ENTRY_PLAZA_DEPTH) < 1e-6,
            f"the boulevard's paving ends at x {paving:.1f}, where the entry plaza starts ({ENTRY_PLAZA_DEPTH} deep to "
            f"the drum's face at x {face:.1f})"),
           (abs(bv["c"] - v["Boulevard"]["y"]) < 1e-6, f"Dalbit-daero's centre line y {bv['c']} is the root's")]
    saebyeok = D["ST"]["EE"]["c"]
    reach = end - saebyeok
    out.append((abs(reach - APPROVED_EXTENSION) <= APPROVED_TOLERANCE,
                f"the extension reaches {reach:.0f} east of Saebyeok-gil's centre line (x {saebyeok}; approved about "
                f"{APPROVED_EXTENSION})"))
    keep = list(D["roadways"]().values()) + list(D["site_walk_rects"]())
    cut = [as_rect(c) for c in v["PlateCuts"]]
    hit = [r for r in keep for c in cut if D["overlaps"](r, c)]
    out.append((not hit, f"the plate cut {cut} leaves every roadway and site walk on the plate"
                + ("" if not hit else f": {hit[:3]}")))
    return out


def checks(ctx, tables):
    v = tables[DISTRICT_KEY]
    profile = ctx.district()["SITE_PROFILE"]
    return check_road(ctx, v, profile) + check_yard(ctx, v) + check_district(ctx, v)
