#!/usr/bin/env python3
"""The Seoul 2100 site (brief 42, builder s1's section of seoul_plan.py): the plaza, the grounds and the district's side.

Loaded by seoul_plan.py with runpy (never run on its own). It exposes the section protocol:
    section(ctx) -> dict            SeoulPlan.Site: the site's design (seoul_landscape.tables: its part rows, Pieces,
                                    PieceKinds, Lowest) and District = district(ctx, profile), profile from
                                    district_plan.py
    checks(ctx, tables) -> list     of (passed, message): the district block's, then seoul_landscape's
The site's design is seoul_landscape.py (the plaza, the entry plaza, the exits, the grounds, the yard and the service
heads). It is loaded at a run only, never at this module's top level (it loads district_plan.py, which loads this
module through seoul_plan.district_interface), and it reads the district-facing values through landscape_district(),
the adapter below: the District block, the boulevard's sidewalks (district_plan's ST), the truck ramp and s5's other
openings from ctx.plate_openings() (S5_OPENINGS_FALLBACK, s5's figures, for any name not yet present). Its design and
checks run once per ctx (landscape(ctx) keeps them on the ctx as LANDSCAPE_CACHE).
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
                stands the setback off it); east to the truck ramp's axis; north on that axis to the ramp's head, a dead
                end with no kerb across it: the roadway runs on into s5's ramp, so a truck drives straight down it (s5's
                option a). The ramp is the plate opening named RAMP_OPENING among the sections' plate openings
                (ctx.plate_openings(), seoul_below's): its axis is the opening's middle x, its head the opening's
                south edge (where the plate stops and the ramp begins). Until s5's section is on this branch the ramp is
                S5_RAMP_FALLBACK, s5's figures, and a check holds the leg to the ramp's axis once s5's ramp is present
    Yard        {x0, y0, x1, y1}: the loading yard (answer 47) on the service road's east side, YARD_SIZE, from the east
                sidewalk's back to the east, its north edge on the ramp's head; the east sidewalk stops at its south
                edge (the district's), so the yard's whole frontage is a driveway off the road
    PlateCuts   [{x0, y0, x1, y1}]: the ground plate's cut under the stadium: the drum's bounding square about the root
                (the site paves between the cut and the drum)
The south leg's x is rounded to a whole stud and the east leg's y rounded down (further from the foundation); the
ramp's figures are s5's as they come.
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
RAMP_OPENING = "TruckRamp"    # seoul_below's plate opening for its truck ramp
# s5's ramp opening (seoul-s5 11da9e8e, plate_openings' "TruckRamp": the ramp 24 wide on axis x 2010, its head at the
# opening's south edge, y -489.6) until seoul_below.py is on this branch; check_ramp compares the leg with the real
# opening once it is.
S5_RAMP_FALLBACK = dict(x0=1998.0, y0=-489.6, x1=2022.0, y1=-297.6, name=RAMP_OPENING)
STADIUM_RADIUS = "stadium_outer_radius"                     # scene.json constants: the drum's outer radius, metres
FOOTING_ROLE = "portal_footing"                             # the rig's footings at grade
YARD_SIZE = (100, 90)         # the loading yard along plan x and y (a truck's turn beside the ramp's head)
PROFILE_KEYS = ("setback", "half", "sidewalk")
APPROVED_EXTENSION = 440      # answer 39 item 5's "about 440 studs east from Saebyeok-gil": reproduced by a check, not
APPROVED_TOLERANCE = 2        # an input
DISTRICT_KEY = "District"     # SeoulPlan.Site's key of this block's values

# ====================================================================== the site's design (seoul_landscape)
LANDSCAPE = "seoul_landscape.py"
LANDSCAPE_CACHE = "_seoul_landscape"   # the ctx attribute holding the design generated for that ctx
# s5's openings the site builds round, until seoul_below.py is on this branch (s5's figures, 1 stud clear of every
# gallery); any of these names ctx.plate_openings() gives replaces its fallback
S5_OPENINGS_FALLBACK = (
    dict(x0=1991.7, y0=-245.3, x1=2025.7, y1=-230.3, name="GoodsLiftPlaza"),
    dict(x0=2011.5, y0=-170.6, x1=2044.5, y1=-148.6, name="North-east service stair"),
)
YARD_STAIR = "Yard service stair"        # s5's stair beside the yard the yard's service head stands over
# the doors onto the site, by opening name, and the face each is on: the goods lift's head (s5's) and the yard's
# service head (mine, over s5's stair)
OPENING_DOORS = {"GoodsLiftPlaza": "E", YARD_STAIR: "N"}
YARD_STAIR_SIZE = (8, 20)                # until s5's is present: a stair this wide (plan x) and long (plan y) north of
                                         # the yard's north-west corner, by the ramp's head (s5's figures)
HEADS = ("North-east service stair", YARD_STAIR)   # s5's stairs the site builds a service head over


def whole(v):
    return float(round(v))


def drum_radius(ctx):
    return ctx.studs(ctx.constants[STADIUM_RADIUS])


def tower_slot(name):
    return CP["rect"](next(t for t in CP["TOWERS"] if t["name"] == name))


def boulevard(ctx):
    return dict(y=ctx.root.y, endX=ctx.root.x - drum_radius(ctx) - ENTRY_PLAZA_DEPTH)


def ramp(ctx):
    """(the truck ramp's plate opening, whether it is s5's own): seoul_below's, else S5_RAMP_FALLBACK."""
    found = [o for o in ctx.plate_openings() if o.get("name") == RAMP_OPENING]
    return (found[0], True) if found else (dict(S5_RAMP_FALLBACK), False)


def ramp_axis(opening):
    """The ramp's axis x and its head's y (the opening's middle x and south edge)."""
    return (opening["x0"] + opening["x1"]) / 2, opening["y0"]


def yard(profile, opening):
    x, head = ramp_axis(opening)
    x0 = x + profile["half"] + profile["sidewalk"]
    return dict(x0=x0, y0=head - YARD_SIZE[1], x1=x0 + YARD_SIZE[0], y1=head)


def service_road(ctx, profile, bv, opening):
    setback, half, sw = (profile[k] for k in PROFILE_KEYS)
    prism = tower_slot(BAMBOO_PRISM)
    gust = ctx.bounds(ctx.objects[GUST_FOUNDATION_ID])
    x = whole(((prism[2] + setback + half) + (gust[0] - setback - half)) / 2)
    y = float(math.floor(gust[1] - setback - half - sw))
    xr, head = ramp_axis(opening)
    legs = [dict(x=x, y=bv["y"]), dict(x=x, y=y), dict(x=xr, y=y), dict(x=xr, y=head)]
    return dict(legs=legs, half=half, sidewalk=sw)


def plate_cuts(ctx):
    r = drum_radius(ctx)
    return [dict(x0=ctx.root.x - r, y0=ctx.root.y - r, x1=ctx.root.x + r, y1=ctx.root.y + r)]


def district(ctx, profile):
    """The district-facing values (the module docstring), from the archive and district_plan.py's street profile."""
    missing = [k for k in PROFILE_KEYS if k not in profile]
    if missing:
        raise KeyError(f"seoul_site: the district profile lacks {missing}")
    bv, (opening, _) = boulevard(ctx), ramp(ctx)
    return dict(Boulevard=bv, ServiceRoad=service_road(ctx, profile, bv, opening), Yard=yard(profile, opening),
                PlateCuts=plate_cuts(ctx))
# ==================================================================================== end of the district-facing block


def yard_stair(yd):
    """The stand-in for s5's stair beside the yard (YARD_STAIR): north of the yard's north-west corner."""
    return dict(x0=yd[0], y0=yd[3], x1=yd[0] + YARD_STAIR_SIZE[0], y1=yd[3] + YARD_STAIR_SIZE[1], name=YARD_STAIR)


def landscape_district(ctx, v):
    """seoul_landscape's district dict from the District block v (seoul_landscape.py's docstring lists its keys)."""
    bv = ctx.district()["ST"]["BV"]
    reach = bv["half"] + bv["sw"][0]
    yd = as_rect(v["Yard"])
    opening, _ = ramp(ctx)
    present = [o for o in ctx.plate_openings() if o.get("name") != RAMP_OPENING]
    names = {o.get("name") for o in present}
    stand = [dict(o) for o in S5_OPENINGS_FALLBACK + (yard_stair(yd),) if o["name"] not in names]
    openings = [dict(o, door=OPENING_DOORS.get(o.get("name"), "")) for o in present + stand]
    road = v["ServiceRoad"]
    return dict(
        boulevard_end_x=v["Boulevard"]["endX"],
        boulevard=(v["Boulevard"]["y"] - reach, v["Boulevard"]["y"] + reach),
        service_road=dict(legs=[(q["x"], q["y"]) for q in road["legs"]], half=road["half"], sidewalk=road["sidewalk"]),
        yard=yd,
        plate_cuts=[as_rect(c) for c in v["PlateCuts"]],
        ramp=as_rect(opening),
        openings=openings,
        heads=[h for h in HEADS if any(o.get("name") == h for o in openings)],
    )


def landscape(ctx):
    """(seoul_landscape's namespace, the District block, its district dict, (tables, site, out)), generated once per
    ctx."""
    cached = getattr(ctx, LANDSCAPE_CACHE, None)
    if cached is None:
        mod = runpy.run_path(str(HERE / LANDSCAPE), run_name="notmain")
        v = district(ctx, ctx.district()["SITE_PROFILE"])
        dv = landscape_district(ctx, v)
        cached = (mod, v, dv, mod["generate"](ctx, dv))
        setattr(ctx, LANDSCAPE_CACHE, cached)
    return cached


def section(ctx):
    _, v, _, (tables, _, _) = landscape(ctx)
    return {**tables, DISTRICT_KEY: v}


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
    gap = rect_gap(yd, needle)
    out.append((gap > 0, f"NEEDLE's foundation {gap:.1f} off the yard"))
    D = ctx.district()
    plate = D["grow"](D["g_district_bounds"](), D["G"]["reach"])
    inside = plate[0] <= yd[0] and plate[1] <= yd[1] and yd[2] <= plate[2] and yd[3] <= plate[3]
    out.append((inside, f"the yard on the ground plate, {plate[2] - yd[2]:.1f} in from its east edge (x {plate[2]:.0f})"))
    opening, _ = ramp(ctx)
    out.append((not D["overlaps"](yd, as_rect(opening)), f"the yard beside the ramp's opening {as_rect(opening)}, "
                "not over it"))
    return out


def rect_gap(a, b):
    return math.hypot(max(b[0] - a[2], 0, a[0] - b[2]), max(b[1] - a[3], 0, a[1] - b[3]))


def check_ramp(ctx, v):
    """The last leg runs on the truck ramp's axis to its head, once s5's ramp is present."""
    opening, own = ramp(ctx)
    x, head = ramp_axis(opening)
    road = v["ServiceRoad"]
    end = road["legs"][-1]
    wide = opening["x1"] - opening["x0"]
    out = [(2 * road["half"] <= wide and opening["x0"] <= end["x"] - road["half"]
            and end["x"] + road["half"] <= opening["x1"],
            f"the carriageway {2 * road['half']:g} runs inside the ramp's {wide:g}")]
    if not own:
        return out + [(True, f"s5's {RAMP_OPENING} isn't on this branch yet: the last leg runs on its figures "
                             f"(S5_RAMP_FALLBACK: axis x {x:g}, head y {head:g})")]
    on = abs(end["x"] - x) < 1e-6 and abs(end["y"] - head) < 1e-6
    return out + [(on, f"the last leg ends at ({end['x']:g}, {end['y']:g}) on s5's {RAMP_OPENING} axis x {x:g} at "
                       f"its head y {head:g}")]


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
    cut = [as_rect(c) for c in v["PlateCuts"] + ctx.plate_openings()]
    hit = [r for r in keep for c in cut if D["overlaps"](r, c)]
    out.append((not hit, f"the plate's cut and openings {cut} leave every roadway and site walk on the plate"
                + ("" if not hit else f": {hit[:3]}")))
    return out


def checks(ctx, tables):
    v = tables[DISTRICT_KEY]
    profile = ctx.district()["SITE_PROFILE"]
    mod, _, dv, generated = landscape(ctx)
    site = mod["seoul_landscape_checks"].run(ctx, tables, dv, lambda *_: generated)
    return check_road(ctx, v, profile) + check_ramp(ctx, v) + check_yard(ctx, v) + check_district(ctx, v) + site
