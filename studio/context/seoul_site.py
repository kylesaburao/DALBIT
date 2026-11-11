#!/usr/bin/env python3
"""The Seoul 2100 site (brief 42, builder s1's section of seoul_plan.py): the plaza, the grounds and the district's side.

Loaded by seoul_plan.py with runpy (never run on its own). It exposes the section protocol:
    section(ctx) -> dict            SeoulPlan.Site: the site's design (seoul_landscape.generate: its part rows, Pieces,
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

The district-facing block (answers 17, 39 items 1 and 5, 47, 62 as revised: the user's route A2, and 77-79: the roads
re-route round the towers' footprints, and the yard and road move, never NEEDLE; answer 109: each tower is found by
its position, seoul_plan.side_tower, never named for its side) is marked below. Every value is
derived from the root (ctx.root, the one placement value), the archive (ctx), the towers' footprints
(ctx.footprints(): seoul_towers', or the archive's until it gives them) and context_plan.py's tower slots; `profile` is
district_plan.py's SITE_PROFILE, the street section the service road copies:
    setback     SETBACK, a tower's least distance from any curb
    half        the service road's half width (one lane each way, as Saebyeok-gil)
    sidewalk    its sidewalks' width (as Saebyeok-gil's)
The values (district(ctx, profile)):
    Boulevard   {y, endX}: Dalbit-daero's centre line (the root's y) and where its paving ends and the entry plaza
                starts, ENTRY_PLAZA_DEPTH short of the drum's west face (the root's x less the stadium's outer radius)
    ServiceRoad {legs, half, sidewalk}: the centre line as axis-aligned points {x, y} from the boulevard: south between
                the Bamboo Prism (context tower BAMBOO_PRISM) and the south tower's footprint (south_tower, every part),
                midway between the prism's slot plus the setback and the half width and the footprint's west edge less
                the same (a check fails when that gap less both sidewalks is negative); south to the lower of the
                footprint's south edge less the setback, the half width and the sidewalk (the north sidewalk's back
                stands the setback off it) and the ramp's head less the yard's depth, the half width and the sidewalk
                (the north sidewalk's back meets the yard's south edge); east to the truck ramp's axis; north on that
                axis to the ramp's head, a dead end with no kerb across it: the roadway runs on into s5's ramp, so a
                truck drives straight down it (s5's option a).
                The ramp is the plate opening named RAMP_OPENING among the sections' plate openings
                (ctx.plate_openings(), seoul_below's). Its axis and head (ramp_axis): the head point s5 gives on the
                entry (RAMP_HEAD_KEY, {x, y}) when it has one; else the opening's long side is the axis, its middle x
                the axis x and its south edge the head (where the plate stops and the ramp begins). The road comes up
                from the south, so a check fails unless the ramp runs north-south with its head at its south end.
                Until s5's section is on this branch the ramp is S5_RAMP_FALLBACK, s5's figures, and a check holds the
                leg to the ramp's axis once s5's ramp is present; another holds the ramp the setback off the east
                tower's footprint (ramp_setback: a FAIL for s5's own ramp, a WARN for the fallback; s5 moves it)
    Yard        {x0, y0, x1, y1}: the loading yard (answer 47) on the service road's east side, YARD_SIZE, from the east
                sidewalk's back to the east, its north edge on the ramp's head; the east sidewalk stops at its south
                edge (the district's), so the yard's whole frontage is a driveway off the road. It keeps the setback off
                the east tower's footprint (east_tower): where its place doesn't, it moves south a stud at a time
                while its south edge stays north of the east leg's north sidewalk, then east up to YARD_EAST_REACH;
                where no place fits it stays put, warns and a check fails. A check holds its south edge on or north of
                the east leg's north sidewalk's back
    PlateCuts   [{x0, y0, x1, y1}]: the ground plate's cuts round the stadium, as axis-aligned rects for district_plan's
                subtract: the drum's bounding square about the root, and, when seoul_towers gives the footprints (its
                towers build their own floors and rafts at grade), each tower's PART_TOWER footprint's bounding rect;
                the site paves and closes from below all of the cuts but the drum's disc and the footprints. Under the
                archive's footprints the towers' foundations sit under the plate, which stays there
The south leg's x is rounded to a whole stud and the east leg's y rounded down (further from the foundation); the
ramp's figures are s5's as they come.
"""
import math
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
GEOM = runpy.run_path(str(HERE / "seoul_landscape_geom.py"), run_name="notmain")   # plan polygons (pure)
SP = runpy.run_path(str(HERE / "seoul_plan.py"), run_name="notmain")   # the plan core's names (its top level only)

# ==================================================================================== the district-facing block
ENTRY_PLAZA_DEPTH = 45        # from the boulevard's paving end to the drum's west face: the extension about 440 east of
                              # Saebyeok-gil (answer 39 item 5)
BAMBOO_PRISM = "ESE-mid"      # context_plan TOWERS: the service road passes east of its slot
RAMP_OPENING = "TruckRamp"    # seoul_below's plate opening for its truck ramp
# s5's ramp opening (seoul-s5 11da9e8e, plate_openings' "TruckRamp": the ramp 24 wide on axis x 2010, its head at the
# opening's south edge, y -489.6) until seoul_below.py is on this branch; check_ramp compares the leg with the real
# opening once it is.
S5_RAMP_FALLBACK = dict(x0=1998.0, y0=-489.6, x1=2022.0, y1=-297.6, name=RAMP_OPENING)
RAMP_HEAD_KEY = "head"        # the TruckRamp entry's optional head point {x, y} (s5's), read before the long-side rule
HEAD_TOL = 1e-6               # a point matches the ramp's head, its south edge or a walk's line within this
STADIUM_RADIUS = "stadium_outer_radius"                     # scene.json constants: the drum's outer radius, metres
FOOTING_ROLE = "portal_footing"                             # the rig's footings at grade
YARD_SIZE = (100, 90)         # the loading yard along plan x and y (a truck's turn beside the ramp's head)
YARD_EAST_REACH = YARD_SIZE[0]   # the yard moves east of the road's sidewalk at most its own width
YARD_STEP = 1                 # the yard moves a whole stud at a time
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
DOOR_KEY = "door"                        # a plate opening's door face (W, S, E or N), s5's own when it gives one
OPENING_DOORS = {"GoodsLiftPlaza": "E", YARD_STAIR: "N"}   # the door face of an opening that gives none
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
    """(axis x, head y, problem) of the ramp (the module docstring): s5's head point (RAMP_HEAD_KEY) when the entry has
    one, else the long side's middle x and the south edge. problem is None when the ramp runs north-south with its head
    at its south end, where the road comes up from the south; else it says why not."""
    x0, y0, x1, y1 = as_rect(opening)
    given = opening.get(RAMP_HEAD_KEY)
    x, head = (given["x"], given["y"]) if given is not None else ((x0 + x1) / 2, y0)
    problem = None
    if y1 - y0 <= x1 - x0:
        problem = f"its long side runs east-west ({x1 - x0:g} by {y1 - y0:g}), not north-south"
    elif abs(head - y0) > HEAD_TOL or not x0 <= x <= x1:
        problem = f"its head ({x:g}, {head:g}) isn't on its south edge (y {y0:g}, x {x0:g}..{x1:g})"
    return x, head, problem


def south_tower(ctx):
    """The archive id of the tower south of the axis (seoul_plan.side_tower, by position): the T and the south leg pass
    west and south of its footprint."""
    return SP["side_tower"](ctx, SP["SIDE_SOUTH"])


def east_tower(ctx):
    """The archive id of the tower east of the drum on the axis (by position): the yard and the truck ramp keep the
    setback off its footprint."""
    return SP["side_tower"](ctx, SP["SIDE_EAST"])


def side_name(ctx, side):
    """A tower named for messages by its side: "the south tower (GUST)"."""
    return f"the {side} tower ({ctx.TOWER_NAMES[SP['side_tower'](ctx, side)]})"


def footprint_bounds(ctx, tower_id):
    """(x0, y0, x1, y1) over every part of a tower's footprint."""
    pts = [p for poly in ctx.tower_footprint(tower_id) for p in poly]
    return (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))


def footprint_gap(ctx, tower_id, rect):
    """The least distance from a plan rect (x0, y0, x1, y1) to a tower's footprint (every part)."""
    return min(GEOM["dist_poly_poly"](poly, GEOM["box_poly"](rect)) for poly in ctx.tower_footprint(tower_id))


def yard_at(x0, y1):
    return dict(x0=x0, y0=y1 - YARD_SIZE[1], x1=x0 + YARD_SIZE[0], y1=y1)


def yard(ctx, profile, opening, south_leg_y):
    """The yard (the module docstring): at its place by the ramp's head, else the nearest place south, then east, that
    keeps the setback off the east tower's footprint; at its place with a WARN when none does."""
    x, head, _ = ramp_axis(opening)
    x0 = x + profile["half"] + profile["sidewalk"]
    floor_y = south_leg_y + profile["half"] + profile["sidewalk"] + YARD_SIZE[1]   # the least y1: above the east leg
    for dx in range(0, YARD_EAST_REACH + 1, YARD_STEP):
        for dy in range(0, max(0, math.floor(head - floor_y)) + 1, YARD_STEP):
            yd = yard_at(x0 + dx, head - dy)
            if footprint_gap(ctx, east_tower(ctx), as_rect(yd)) >= profile["setback"]:
                return yd
    print(f"WARN seoul_site: no place for the yard keeps the setback {profile['setback']} off "
          f"{side_name(ctx, SP['SIDE_EAST'])}'s footprint (south to y1 {floor_y:g}, east {YARD_EAST_REACH}): it stays "
          "by the ramp's head and check_yard fails")
    return yard_at(x0, head)


def service_road(ctx, profile, bv, opening):
    """The service road's centre line (the module docstring's ServiceRoad): the east leg's y the lower of the south
    tower's and the yard's, so the yard fits between the leg's north walk and the ramp's head."""
    setback, half, sw = (profile[k] for k in PROFILE_KEYS)
    prism = tower_slot(BAMBOO_PRISM)
    south = footprint_bounds(ctx, south_tower(ctx))
    x = whole(((prism[2] + setback + half) + (south[0] - setback - half)) / 2)
    xr, head, _ = ramp_axis(opening)
    y = float(min(math.floor(south[1] - setback - half - sw), math.floor(head - YARD_SIZE[1] - half - sw)))
    legs = [dict(x=x, y=bv["y"]), dict(x=x, y=y), dict(x=xr, y=y), dict(x=xr, y=head)]
    return dict(legs=legs, half=half, sidewalk=sw)


def plate_cuts(ctx):
    """The drum's bounding square, then each tower's bounding rect when its footprint is seoul_towers' (the docstring's
    PlateCuts)."""
    r = drum_radius(ctx)
    out = [dict(x0=ctx.root.x - r, y0=ctx.root.y - r, x1=ctx.root.x + r, y1=ctx.root.y + r)]
    if ctx.footprint_source() != SP["TOWERS_SOURCE"]:
        return out
    for f in ctx.footprints():
        if f[ctx.FP_PART] == ctx.PART_TOWER:
            xs, ys = [p[0] for p in f[ctx.FP_POINTS]], [p[1] for p in f[ctx.FP_POINTS]]
            out.append(dict(x0=min(xs), y0=min(ys), x1=max(xs), y1=max(ys)))
    return out


def district(ctx, profile):
    """The district-facing values (the module docstring), from the archive and district_plan.py's street profile."""
    missing = [k for k in PROFILE_KEYS if k not in profile]
    if missing:
        raise KeyError(f"seoul_site: the district profile lacks {missing}")
    bv, (opening, _) = boulevard(ctx), ramp(ctx)
    road = service_road(ctx, profile, bv, opening)
    return dict(Boulevard=bv, ServiceRoad=road, Yard=yard(ctx, profile, opening, road["legs"][1]["y"]),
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
    openings = [dict(o, **{DOOR_KEY: o.get(DOOR_KEY) or OPENING_DOORS.get(o.get("name"), "")}) for o in present + stand]
    road = v["ServiceRoad"]
    return dict(
        boulevard_end_x=v["Boulevard"]["endX"],
        boulevard=(v["Boulevard"]["y"] - reach, v["Boulevard"]["y"] + reach),
        boulevard_walk_ends=tuple(ctx.district()["BV_WALK_ENDS"]),
        service_road=dict(legs=[(q["x"], q["y"]) for q in road["legs"]], half=road["half"], sidewalk=road["sidewalk"]),
        yard=yd,
        plate_cuts=[as_rect(c) for c in v["PlateCuts"]],
        ramp=as_rect(opening),
        openings=openings,
        heads=[h for h in HEADS if any(o.get("name") == h for o in openings)],
        footprints=ctx.footprints(),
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


def nearest(ctx, f, poly_f):
    """(distance, what) of what stands on the ground nearest: f(point) over the archive's outline points but the
    towers', poly_f(polygon) over the footprints (ctx.footprints())."""
    return min([(f(p), o["id"]) for o in ctx.ground_objects() for p in ctx.outline(o)]
               + [(poly_f(fp[ctx.FP_POINTS]), f"{fp[ctx.FP_NAME]}'s {fp[ctx.FP_PART]}") for fp in ctx.footprints()])


def check_road(ctx, v, profile):
    road = v["ServiceRoad"]
    reach = road["half"] + road["sidewalk"]
    pts = [(q["x"], q["y"]) for q in road["legs"]]
    out = []
    for a, b in zip(pts, pts[1:]):
        d, what = nearest(ctx, lambda p, a=a, b=b: seg_dist(p, a, b) - reach,
                          lambda poly, a=a, b=b: GEOM["dist_poly_poly"](poly, [a, b]) - reach)
        out.append((d >= profile["setback"], f"service road leg {a} to {b}: its sidewalks' backs {d:.1f} from the "
                    f"development ({what}), at least the setback {profile['setback']}"))
    prism = tower_slot(BAMBOO_PRISM)
    gap = pts[0][0] - road["half"] - prism[2]
    out.append((gap >= profile["setback"], f"service road's west curb {gap:.1f} east of the {BAMBOO_PRISM} slot "
                f"(setback {profile['setback']})"))
    south, name = footprint_bounds(ctx, south_tower(ctx)), side_name(ctx, SP["SIDE_SOUTH"])
    reach = profile["setback"] + road["half"] + road["sidewalk"]   # the setback, the curb and the sidewalk
    room = (south[0] - reach) - (prism[2] + reach)
    out.append((room >= 0, f"the T's room between the {BAMBOO_PRISM} slot and {name}'s footprint (west edge x "
                f"{south[0]:.1f}), each less the setback, the half width and the sidewalk: {room:.1f}"
                + ("" if room >= 0 else f": negative, so no south leg fits there ({name} or the road must move)")))
    return out


def check_yard(ctx, v):
    yd = as_rect(v["Yard"])
    disc = rect_dist(yd, (ctx.root.x, ctx.root.y)) - drum_radius(ctx)
    out = [(disc > 0, f"the yard {yd} {disc:.1f} outside the stadium's disc (radius {drum_radius(ctx):.0f})")]
    road = v["ServiceRoad"]
    walk = road["legs"][-2]["y"] + road["half"] + road["sidewalk"]   # the east leg's north sidewalk's back
    out.append((yd[1] >= walk - HEAD_TOL, f"the yard's south edge (y {yd[1]:g}) clears the east leg's north walk "
                                          f"(its back y {walk:g})"))
    d, what = nearest(ctx, lambda p: rect_dist(yd, p), lambda poly: GEOM["dist_poly_poly"](poly, GEOM["box_poly"](yd)))
    out.append((d > 0, f"nothing of the development inside the yard: the nearest, {what}, {d:.1f} off"))
    feet = [p for o in ctx.role(FOOTING_ROLE) for p in ctx.outline(o)]
    out.append((bool(feet) and min(rect_dist(yd, p) for p in feet) > 0,
                f"the rig's footings ({FOOTING_ROLE}) {min(rect_dist(yd, p) for p in feet):.1f} off the yard"))
    D = ctx.district()
    gap, east = footprint_gap(ctx, east_tower(ctx), yd), side_name(ctx, SP["SIDE_EAST"])
    out.append((gap >= D["SETBACK"], f"the yard {gap:.1f} off {east}'s footprint (at least the setback "
                f"{D['SETBACK']})"))
    plate = D["grow"](D["g_district_bounds"](), D["G"]["reach"])
    inside = plate[0] <= yd[0] and plate[1] <= yd[1] and yd[2] <= plate[2] and yd[3] <= plate[3]
    out.append((inside, f"the yard on the ground plate, {plate[2] - yd[2]:.1f} in from its east edge "
                        f"(x {plate[2]:.0f})"))
    opening, _ = ramp(ctx)
    out.append((not D["overlaps"](yd, as_rect(opening)), f"the yard beside the ramp's opening {as_rect(opening)}, "
                "not over it"))
    return out


def ramp_setback(own, rect, gap, setback, tower):
    """(passed, message, warn) of the truck ramp's setback off the east tower's footprint (tower, its side_name), gap
    the least distance: s5's own TruckRamp short of the setback fails (answer 78: s5 moves it); s1's fallback copy of
    s5's figures (S5_RAMP_FALLBACK) short of it passes with a WARN line, since it becomes a FAIL once s5's TruckRamp is
    present."""
    whose = f"s5's {RAMP_OPENING}" if own else f"{RAMP_OPENING} (S5_RAMP_FALLBACK, s1's copy of s5's figures)"
    msg = f"{whose} {rect} {gap:.1f} off {tower}'s footprint (at least the setback {setback})"
    if gap >= setback:
        return True, msg, False
    if own:
        return False, msg + f"; FAIL: s5's {RAMP_OPENING} must move (answer 78), the last leg follows its axis", False
    return True, msg + (f"; WARN: on s1's fallback copy of s5's figures; becomes FAIL when s5's {RAMP_OPENING} is "
                        "present (answer 78: s5 moves it)"), True


def check_ramp(ctx, v):
    """The ramp runs north-south with its head at its south end and the last leg comes up from the south into it;
    the last leg runs on the truck ramp's axis to its head, once s5's ramp is present."""
    opening, own = ramp(ctx)
    x, head, problem = ramp_axis(opening)
    road = v["ServiceRoad"]
    end, east = road["legs"][-1], road["legs"][-2]
    wide = opening["x1"] - opening["x0"]
    why = "" if problem is None else f": {problem}"
    out = [(problem is None, f"the {RAMP_OPENING} {as_rect(opening)} runs north-south, its head (y {head:g}) at its "
                             f"south end, where the road comes up from the south{why}"),
           (east["y"] < end["y"], f"the east leg (y {east['y']:g}) south of the ramp's head (y {end['y']:g}): the "
                                  "last leg runs north into it"),
           (2 * road["half"] <= wide and opening["x0"] <= end["x"] - road["half"]
            and end["x"] + road["half"] <= opening["x1"],
            f"the carriageway {2 * road['half']:g} runs inside the ramp's {wide:g}")]
    setback = ctx.district()["SETBACK"]
    gap = footprint_gap(ctx, east_tower(ctx), as_rect(opening))
    passed, msg, warn = ramp_setback(own, as_rect(opening), gap, setback, side_name(ctx, SP["SIDE_EAST"]))
    if warn:
        print(f"WARN seoul_site: {msg}")
    out.append((passed, msg))
    if not own:
        return out + [(True, f"s5's {RAMP_OPENING} isn't on this branch yet: the last leg runs on its figures "
                             f"(S5_RAMP_FALLBACK: axis x {x:g}, head y {head:g})")]
    on = abs(end["x"] - x) < HEAD_TOL and abs(end["y"] - head) < HEAD_TOL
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
