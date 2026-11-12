#!/usr/bin/env python3
"""Offline test of the Seoul site's tower handling (studio/context/seoul_site.py, seoul_landscape_geom.py and
seoul_plan.py's footprint protocol): the truck ramp's setback off the east tower (a WARN on s1's fallback copy of
s5's figures, driven by plate openings with no TruckRamp whether or not s5's section is present; a synthetic s5
TruckRamp FAILs at the same rect and PASSes clear of the setback, never the WARN); the road's last leg and the
yard derived from the ramp (its head point when given, else its long side; the east leg drops so the yard fits between
its walk and a head too close to the south tower's line); concave footprints (a tower clipped to the drum's line):
point in polygon, distances, convex pieces, cuts, the protocol's validation and the walk's reflex corners; and the
towers' Root.landmarks: each tower's at its footprint's area centroid (seoul_towers' footprints) or the archive's spot
(the fallback), GUST north of the axis, SKY GATE south and NEEDLE east (answers 88 and 109), and the north promenade's
run ending over the east tower's area centroid; the yard's link to the east tower's south walk: straight north, or
east then north with the yard west of the tower, and a FAIL naming it where it can't be placed; a service head
opening on the road's last leg's band: the band ends short of it, its door moves off the band to the face toward the
yard, nothing overlaps another owner and the door is reachable; a service head whose stair outline lies on the plaza
inside the drum's plate cut (s5's walls_in: the opening is the head's whole outline), beside an exit's band: its head
is built, nothing overlaps another owner, the cut stays closed from below round it, every exit stays paved and its
door is reachable; s5's door span (door_from, door_to): a head's door on the span where it can stand, centred where
s5 gives none (absent or both 0), and centred with a WARN naming the span where the span meets an owner or runs past
the opening's side. The boulevard's links keep a walk off a tower over their run (link_line); the ground's run east
of the plate's edge under a tower standing past it (district_plan.g_plate_east) and the Site's grounds over it; and
s5's north-east service stair at its preferred head corner where it fits (at NE_SERVICE_AT, its passage in three
legs round Stair L1-L2 A's reservation), else where the search places it. The locks (seoul_landscape_base's
FAMILY_FLAGS): Out refuses a part without its family's flags, and every row the real section writes is locked, lights
included.
Run from the repo root: python3 studio/context/tests/seoul_site_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
import contextlib
import io
import math
import os
import runpy
import sys
import types

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_landscape_base as base  # noqa: E402
import seoul_landscape_checks as site_checks  # noqa: E402
import seoul_landscape_geom as geom  # noqa: E402

SP = runpy.run_path(os.path.join(CONTEXT, "seoul_plan.py"), run_name="notmain")
SITE = runpy.run_path(os.path.join(CONTEXT, "seoul_site.py"), run_name="notmain")
EPS = 1e-6
WARN_LINE = "WARN seoul_site:"
# a footprint with a notch (a reflex vertex at (10, 8)), as a tower clipped to the drum's line is concave
NOTCHED = [(0.0, 0.0), (20.0, 0.0), (20.0, 20.0), (10.0, 8.0), (0.0, 20.0)]
BOWTIE = [(0.0, 0.0), (10.0, 10.0), (10.0, 0.0), (0.0, 10.0)]
IN_NOTCH = (10.0, 12.0)          # outside the footprint, inside its hull
SAMPLE_STEP = 0.5
# a square whose bottom edge carries a dense run of vertices (as a footprint cut along the drum's arc): its centre is
# the square's, not the vertex mean, which the run pulls down
DENSE = [(float(x), 0.0) for x in range(20)] + [(20.0, 0.0), (20.0, 20.0), (0.0, 20.0)]
SQUARE_CENTRE = (10.0, 10.0)
SMALL = [(30.0, 0.0), (40.0, 0.0), (40.0, 10.0), (30.0, 10.0)]
PAIR_CENTRE = (15.0, 9.0)        # (400 * (10, 10) + 100 * (35, 5)) / 500

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def area(poly):
    return sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(len(poly))) / 2


def ramp_case(opening):
    """(checks, printed, ctx) of check_ramp on a fresh ctx. opening None drives the fallback: the sections' plate
    openings with any TruckRamp taken out, so seoul_site falls back to S5_RAMP_FALLBACK whether or not s5's section
    is present. Else opening is a synthetic s5 TruckRamp among the plate openings, in place of any real one."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    others = [o for o in ctx.plate_openings() if o.get("name") != SITE["RAMP_OPENING"]]
    given = [] if opening is None else [dict(opening)]
    ctx.plate_openings = lambda: [dict(o) for o in others + given]
    with contextlib.redirect_stdout(io.StringIO()):
        v = SITE["district"](ctx, ctx.district()["SITE_PROFILE"])
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        results = SITE["check_ramp"](ctx, v)
    return results, out.getvalue(), ctx


def setback_line(results):
    return [r for r in results if SITE["RAMP_OPENING"] in r[1] and "off the east tower" in r[1]]


def with_head(opening):
    """opening with s5's head point (RAMP_HEAD_KEY) given at its south edge's middle."""
    head = dict(x=(opening["x0"] + opening["x1"]) / 2, y=opening["y0"])
    return dict(opening, **{SITE["RAMP_HEAD_KEY"]: head})


def test_ramp():
    results, printed, ctx = ramp_case(None)
    setback = setback_line(results)
    gap = SITE["footprint_gap"](ctx, SITE["east_tower"](ctx), SITE["as_rect"](SITE["S5_RAMP_FALLBACK"]))
    check(gap < ctx.district()["SETBACK"], f"the fallback ramp overlaps the east tower's setback (gap {gap:.1f})")
    check(len(setback) == 1 and setback[0][0], "the fallback ramp's setback check passes")
    check(len(setback) == 1 and "WARN: on s1's fallback copy of s5's figures; becomes FAIL when s5's TruckRamp is "
          "present" in setback[0][1], "the fallback ramp's message says WARN and when it becomes a FAIL")
    check(WARN_LINE in printed, "the fallback ramp prints a WARN line")
    check(all(passed for passed, _ in results), "no ramp check fails on the fallback")
    test_ramp_own(ctx)
    near = SITE["ramp_setback"](False, (0, 0, 1, 1), 40.0, 30.0, "the east tower (X)")
    check(near == (True, near[1], False) and "WARN" not in near[1],
          "a ramp clear of the setback is neither WARN nor FAIL")


def test_ramp_own(ctx):
    """A synthetic s5 TruckRamp (its head point given, RAMP_HEAD_KEY) is judged by the setback alone: at the
    fallback's rect it FAILs, moved south clear of the east tower's footprint it PASSes; neither is the fallback's
    WARN."""
    base = with_head(SITE["S5_RAMP_FALLBACK"])
    results, printed, _ = ramp_case(base)
    setback = setback_line(results)
    check(len(setback) == 1 and not setback[0][0], "s5's TruckRamp at the same rect fails the setback check")
    check(len(setback) == 1 and setback[0][1].startswith("s5's TruckRamp") and "FAIL: s5's TruckRamp" in setback[0][1],
          "s5's TruckRamp's message says FAIL")
    check(WARN_LINE not in printed, "s5's TruckRamp prints no WARN line")
    tower = SP["TOWER_NAMES"][SITE["east_tower"](ctx)]
    south = min(p[1] for f in ctx.footprints() if f[SP["FP_NAME"]] == tower for p in f[SP["FP_POINTS"]])
    clear = with_head(shifted(base, 0, south - 2 * ctx.district()["SETBACK"] - base["y1"]))
    results, printed, ctx = ramp_case(clear)
    setback = setback_line(results)
    gap = SITE["footprint_gap"](ctx, SITE["east_tower"](ctx), SITE["as_rect"](clear))
    check(gap >= ctx.district()["SETBACK"], f"the moved TruckRamp clears the east tower's setback (gap {gap:.1f})")
    check(len(setback) == 1 and setback[0][0] and setback[0][1].startswith("s5's TruckRamp")
          and "WARN" not in setback[0][1] and "FAIL" not in setback[0][1],
          f"s5's TruckRamp clear of the setback passes, neither WARN nor FAIL: {setback}")
    check(WARN_LINE not in printed, "s5's TruckRamp clear of the setback prints no WARN line")


def own_ramp(opening):
    """(District values, check_ramp's and check_yard's results) on a fresh ctx with s5's TruckRamp at opening."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    ctx.plate_openings = lambda: [dict(opening)]
    with contextlib.redirect_stdout(io.StringIO()):
        v = SITE["district"](ctx, ctx.district()["SITE_PROFILE"])
        return v, SITE["check_ramp"](ctx, v), SITE["check_yard"](ctx, v), ctx


def shifted(opening, dx, dy):
    return dict(opening, x0=opening["x0"] + dx, x1=opening["x1"] + dx, y0=opening["y0"] + dy, y1=opening["y1"] + dy)


def test_ramp_derived():
    """A ramp whose head stands less than the yard's depth north of the south tower's line (s5's v2 re-layout): the
    east leg drops to fit the yard, the last leg runs north on the ramp's axis into its head, the yard clears the
    walk."""
    base = dict(SITE["S5_RAMP_FALLBACK"])
    v, _, _, _ = own_ramp(base)
    road = v["ServiceRoad"]
    walk = road["half"] + road["sidewalk"]
    line = road["legs"][-2]["y"]                   # the south tower's line (the fallback's head leaves room above it)
    opening = shifted(base, -SITE["YARD_SIZE"][0], line + walk + SITE["YARD_SIZE"][1] / 2 - base["y0"])
    v, ramp_checks, yard_checks, _ = own_ramp(opening)
    legs, yd = v["ServiceRoad"]["legs"], SITE["as_rect"](v["Yard"])
    axis, head = (opening["x0"] + opening["x1"]) / 2, opening["y0"]
    check(legs[-2]["y"] == math.floor(head - SITE["YARD_SIZE"][1] - walk) and legs[-2]["y"] < line,
          f"the east leg drops below the south tower's line {line:g} to fit the yard (y {legs[-2]['y']:g})")
    check(abs(legs[-1]["x"] - axis) < EPS and abs(legs[-1]["y"] - head) < EPS and legs[-2]["x"] == legs[-1]["x"],
          f"the last leg runs north on the axis x {axis:g} to the head y {head:g}")
    check(yd[1] >= legs[-2]["y"] + walk and yd[3] <= head + EPS,
          f"the yard {yd} lies between the east leg's walk and the ramp's head")
    failed = [m for ok, m in ramp_checks + yard_checks if not ok]
    check(not failed, f"check_ramp and check_yard pass on the moved ramp: {failed}")
    inside = opening["x0"] + SITE["YARD_STEP"]    # a head point off the middle, still on the south edge
    v, _, _, _ = own_ramp(dict(opening, **{SITE["RAMP_HEAD_KEY"]: dict(x=inside, y=head)}))
    check(abs(v["ServiceRoad"]["legs"][-1]["x"] - inside) < EPS, "a given head point is read before the long side")
    north = dict(opening, **{SITE["RAMP_HEAD_KEY"]: dict(x=axis, y=opening["y1"])})
    _, ramp_checks, _, _ = own_ramp(north)
    check(any(not ok and "isn't on its south edge" in m for ok, m in ramp_checks), "a head at the north end fails")
    wide = dict(opening, x1=opening["x0"] + (opening["y1"] - opening["y0"]),
                y1=opening["y0"] + (opening["x1"] - opening["x0"]))
    _, ramp_checks, _, _ = own_ramp(wide)
    check(any(not ok and "runs east-west" in m for ok, m in ramp_checks), "an east-west ramp fails")


def test_concave():
    check(geom.is_simple(NOTCHED) and not geom.is_simple(BOWTIE), "is_simple: the notched polygon, not the bowtie")
    check(not geom.is_convex(NOTCHED), "the notched polygon isn't convex")
    check(not geom.in_poly(IN_NOTCH, NOTCHED), "in_poly: a point in the notch is outside")
    check(geom.in_poly((10.0, 4.0), NOTCHED) and geom.in_poly((20.0, 10.0), NOTCHED), "in_poly: inside and on an edge")
    want = 40 / math.sqrt(244)    # (10, 12) to the edge (20, 20)-(10, 8)
    check(abs(geom.dist_pt_poly(IN_NOTCH, NOTCHED) - want) < EPS, "dist_pt_poly into the notch is to its nearest edge")
    square = geom.box_poly((9.0, 14.0, 11.0, 16.0))
    d = geom.dist_poly_poly(NOTCHED, square)
    check(d > 0 and abs(d - min(geom.dist_pt_poly(p, NOTCHED) for p in square)) < EPS,
          f"dist_poly_poly: a square in the notch stands clear ({d:.3f}), not on the hull")
    check(geom.dist_poly_poly(NOTCHED, geom.box_poly((9.0, 2.0, 11.0, 4.0))) == 0.0, "dist_poly_poly: inside is 0")
    parts = geom.convex_parts(NOTCHED)
    check(all(geom.is_convex(p) and area(p) > 0 for p in parts), "convex_parts gives convex CCW pieces")
    check(abs(sum(area(p) for p in parts) - area(NOTCHED)) < EPS, "convex_parts covers the polygon's area exactly")
    pts = [(x, y) for x in geom.frange(0.25, 20, SAMPLE_STEP) for y in geom.frange(0.25, 20, SAMPLE_STEP)]
    check(all(geom.in_poly(p, NOTCHED) == any(geom.in_poly(p, q) for q in parts) for p in pts),
          "convex_parts' union is the polygon at every sample")
    check(geom.convex_parts(geom.box_poly((0, 0, 4, 2))) == [geom.box_poly((0, 0, 4, 2))], "a convex one stays whole")
    rect = (10.0, 14.0, 6.0, 2.0, 0.0)     # across the notch, its ends over the footprint
    pieces = geom.clip_fit(rect, parts, 0.1, 1.0)
    check(bool(pieces) and all(not geom.overlap(geom.rect_pts(q), p, 0.0) for q in pieces for p in parts),
          f"clip_fit against the convex pieces keeps clear of the footprint ({len(pieces)} pieces)")
    check(any(geom.in_poly((q[0], q[1]), geom.box_poly((8.0, 12.0, 12.0, 16.0))) for q in pieces),
          "clip_fit keeps the notch paved")
    reach = geom.strip_reach(NOTCHED, (10.0, 30.0), (0.0, -1.0), 0.5)
    want = 30.0 - (8.0 + 0.5 * 12.0 / 10.0)   # the strip's edge x 9.5 meets the notch's side at y 8.6
    check(reach is not None and abs(reach - want) < EPS, f"strip_reach down into the notch meets its sides ({reach})")


def test_protocol():
    entry = SP["footprint_entry"]
    ok = entry(dict(name="GUST", part=SP["PART_TOWER"], points=NOTCHED), "test")
    check(ok[SP["FP_POINTS"]] == NOTCHED, "footprint_entry accepts a concave CCW polygon")
    for bad, why in ((list(reversed(NOTCHED)), "a clockwise one"), (BOWTIE, "a self-intersecting one")):
        try:
            entry(dict(name="GUST", part=SP["PART_TOWER"], points=bad), "test")
            check(False, f"footprint_entry rejects {why}")
        except ValueError:
            pass


def test_reflex_corner():
    land = runpy.run_path(os.path.join(CONTEXT, "seoul_landscape.py"), run_name="notmain")
    edges = land["tower_edges"](NOTCHED)
    reflex = [e for e in edges if e[5] < 0]
    check(len(reflex) == 1 and reflex[0][1] == (20.0, 20.0), "tower_edges finds the one reflex corner, at (10, 8)")
    run, lap, over = land["corner_reach"](12.0, reflex[0][5])
    check(run == 0.0 and lap > 0 and over, "at a reflex corner a walk runs no further and its last lap lies over the "
          "next one")
    run, lap, over = land["corner_reach"](12.0, math.pi / 2)
    check(run > 0 and lap == 0.0 and not over, "at a right angle a walk runs past the corner, flush with the next")


class LawnOut:
    """A stand-in for seoul_landscape's builder: lawn() calls o.w.meta and o.box; it keeps each box's rect."""
    def __init__(self):
        self.rects = []
        self.w = types.SimpleNamespace(meta=lambda *_: None)

    def box(self, rect, *_, **__):
        self.rects.append(rect)


def test_band_touch():
    """A keep-out or footprint that only touches a band (meets it along an edge) does not overlap it: it neither moves
    an axis path nor cuts a lawn row; one across the band does both."""
    land = runpy.run_path(os.path.join(CONTEXT, "seoul_landscape.py"), run_name="notmain")
    site = types.SimpleNamespace(cx=5.0, foundations=[[(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]])
    check(land["axis_x"](site, 10.0, 20.0) == site.cx, "axis_x: a footprint touching the band's edge leaves the axis")
    check(land["axis_x"](site, 5.0, 20.0) != site.cx, "axis_x: a footprint across the band moves the path beside it")
    joint, far = land["JOINT"], 10 * land["D"]["plaza_r"]
    box, x0, x1 = (40.0, 40.0, 60.0, 60.0), 0.0, 100.0
    site = types.SimpleNamespace(bounds=(x0, 0.0, x1, 100.0), district_boxes=[box], block_boxes=[], solid_parts=[],
                                 galleries=[], cx=far, cy=far, east=None, east_x1=lambda y0, y1: x1,
                                 at=lambda ang, r: (far + r * math.cos(ang), far + r * math.sin(ang)))
    o = LawnOut()
    land["lawn"](site, o)
    rows = {}
    for cx, cy, hu, hv, _ in o.rects:
        if not x0 <= cx <= x1:           # the plaza's ring of lawn, round the far plaza
            continue
        key = (round(cy - hv, 6), round(cy + hv, 6))
        rows[key] = rows.get(key, 0.0) + 2 * hu
    lo, hi = box[1] - joint, box[3] + joint
    cut = (box[2] - box[0]) + 4 * joint
    for (ya, yb), width in sorted(rows.items()):
        inside = ya >= lo - EPS and yb <= hi + EPS
        want = (x1 - x0) - cut if inside else x1 - x0
        check(abs(width - want) < EPS, f"lawn row {ya}..{yb}: {width} of lawn ({want}: cut only where the keep-out "
              "overlaps the row, not where it touches it)")
    check(any(ya >= lo - EPS and yb <= hi + EPS for ya, yb in rows) and any(yb <= lo + EPS for _, yb in rows),
          "lawn rows both beside and across the keep-out")


def fan_centroid(polys):
    """The area centroid by a fan of triangles from each polygon's first vertex (independent of poly_centroid's sum)."""
    total = sx = sy = 0.0
    for poly in polys:
        a = poly[0]
        for b, c in zip(poly[1:], poly[2:]):
            w = ((b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])) / 2
            total += w
            sx += w * (a[0] + b[0] + c[0]) / 3
            sy += w * (a[1] + b[1] + c[1]) / 3
    return sx / total, sy / total


def near(p, q):
    return math.dist(p, q) < EPS


def test_centroid():
    check(near(geom.poly_centroid([DENSE]), SQUARE_CENTRE) and geom.poly_center(DENSE)[1] < SQUARE_CENTRE[1],
          f"poly_centroid of a square with a dense run of vertices is its centre {SQUARE_CENTRE} "
          f"({geom.poly_centroid([DENSE])}), where the vertex mean is pulled to {geom.poly_center(DENSE)}")
    check(near(geom.poly_centroid([geom.box_poly((0, 0, 20, 20)), SMALL]), PAIR_CENTRE),
          f"poly_centroid weights two polygons by area: {PAIR_CENTRE}")
    check(near(geom.poly_centroid([NOTCHED]), fan_centroid([NOTCHED])), "poly_centroid of a concave polygon")


def test_landmarks():
    """Each tower's landmark is its PART_TOWER footprints' area centroid under seoul_towers' footprints, inside its
    footprint, on its side of the axis (GUST north, SKY GATE south, NEEDLE east, by position), and side_tower agrees;
    with the archive's footprints, the archive's spot."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    marks = SP["landmarks"](ctx)
    check(ctx.footprint_source() == SP["TOWERS_SOURCE"], f"the footprints are seoul_towers' ({ctx.footprint_source()})")
    for tid, key in SP["TOWER_LANDMARKS"]:
        polys = [f[SP["FP_POINTS"]] for f in ctx.footprints()
                 if f[SP["FP_NAME"]] == SP["TOWER_NAMES"][tid] and f[SP["FP_PART"]] == SP["PART_TOWER"]]
        want = fan_centroid(polys)
        check(near(marks[key], want), f"landmark {key} {marks[key]} is its footprint's area centroid {want}")
        check(any(geom.in_poly(marks[key], q) for q in polys), f"landmark {key} lies inside its footprint")
    root = ctx.root
    by_key = {key: tid for tid, key in SP["TOWER_LANDMARKS"]}
    sides = ((SP["SIDE_NORTH"], "gust", lambda p: p[1] > root.y),
             (SP["SIDE_SOUTH"], "skyGate", lambda p: p[1] < root.y),
             (SP["SIDE_EAST"], "needle", lambda p: p[0] > root.x and abs(p[1] - root.y) < EPS))
    for side, key, on_side in sides:
        check(on_side(marks[key]), f"landmark {key} {marks[key]} stands {side} of the root {tuple(root)}")
        check(SP["side_tower"](ctx, side) == by_key[key], f"side_tower {side} is {key}'s tower")
    ctx.footprint_source = lambda: SP["ARCHIVE_SOURCE"]
    for tid, key in SP["TOWER_LANDMARKS"]:
        check(near(SP["landmarks"](ctx)[key], SP["tower_point"](ctx, tid)),
              f"with the archive's footprints, landmark {key} is the archive's spot")


def test_promenade():
    """The north promenade runs to over the east tower's centre: Site.east_x is the east tower's area centroid x and
    the run's east end lies a path's half width and a pad past it. Returns the real section's tables (test_locks reads
    them)."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    mod, _, _, (tables, site, _) = SITE["landscape"](ctx)
    east = SP["side_tower"](ctx, SP["SIDE_EAST"])
    polys = [f[SP["FP_POINTS"]] for f in ctx.footprints()
             if f[SP["FP_NAME"]] == SP["TOWER_NAMES"][east] and f[SP["FP_PART"]] == SP["PART_TOWER"]]
    want = fan_centroid(polys)[0]
    check(site.east_name == SP["TOWER_NAMES"][east], f"Site.east_name is the east tower ({site.east_name})")
    check(abs(site.east_x - want) < EPS, f"Site.east_x {site.east_x} is the east tower's area centroid x {want}")
    end = want + mod["D"]["path"] / 2 + mod["D"]["pad"]
    check(abs(site.north_run[1] - end) < EPS, f"the promenade's run ends at {site.north_run[1]}, over the east "
          f"tower's centre a path's half width and a pad on ({end})")
    return tables


UNKNOWN_FAMILY = "NotAFamily"    # a family Fam doesn't name
UNIT = (0.0, 0.0, 0.5, 0.5, 0.0)  # a unit rect (cx, cy, half u, half v, yaw) for Out.box


def refused(write):
    try:
        write()
    except ValueError:
        return True
    return False


def test_locks(tables):
    """Catches a part written without its family's required flags (seoul_landscape_base.FAMILY_FLAGS, docs/ops/gates.md
    "Structural lock": everything in DalbitSeoul is locked, lights included): Out refuses an unlocked part in every
    family, a decor-only one, one in a family Fam doesn't name, an unlocked door leaf, an unlocked lawn part (planting)
    and an unlocked light (a Glow part, decor and no shadow only), writing none of them, and writes a locked part, a
    locked leaf and a locked light. On the real section's tables: every row is locked."""
    rows = base.ROWS
    o = base.Out(types.SimpleNamespace(rows=rows["RowWriter"]))
    gate = o.w.model("Test" + base.Fam.DOOR)
    fams = [f for f in base.FAMILIES if refused(lambda f=f: o.box(UNIT, 0, 1, base.F_SLAB, f, 0, flags=""))]
    check(sorted(fams) == sorted(base.FAMILIES) and set(base.FAMILY_FLAGS) == set(base.FAMILIES),
          f"every family refuses an unlocked part ({len(fams)} of {len(base.FAMILIES)}) and has its flags")
    check(refused(lambda: o.box(UNIT, 0, 1, base.F_SLAB, base.Fam.YARD, 0, flags=base.FLAG_D)),
          "a decor-only part is refused")
    check(refused(lambda: o.box(UNIT, 0, 1, base.F_SLAB, UNKNOWN_FAMILY, 0)), "a part of an unknown family is refused")
    check(refused(lambda: o.leaf(gate, 0, 0, 0, 1, 1, 1, base.F_BRONZE, 0, flags="")),
          "an unlocked door leaf is refused")
    check(refused(lambda: o.box(UNIT, 0, 1, base.F_LAWN, base.Fam.LAWN, 0, flags="")),
          "an unlocked lawn part is refused (planting locks)")
    check(refused(lambda: o.box(UNIT, 0, 1, base.F_GLOW, base.Fam.SERVICE, 0, flags=base.FLAG_D + base.FLAG_N)),
          "an unlocked light is refused (lights lock)")
    check(o.w.count() == 0, f"a refused part is never written ({o.w.count()} written)")
    o.box(UNIT, 0, 1, base.F_SLAB, base.Fam.PLAZA_SLABS, 0)
    o.leaf(gate, 0, 0, 0, 1, 1, 1, base.F_BRONZE, 0)
    o.box(UNIT, 0, 1, base.F_GLOW, base.Fam.SERVICE, 0, flags=base.FLAG_D + base.FLAG_N + base.FLAG_S)
    check(o.w.count() == 3, "a locked part, a locked leaf and a locked light are written")
    decoded = rows["reader"](tables).decoded()
    parts = decoded[rows["KEY_PARTS"]]
    finish = rows["FIELDS"][rows["KEY_PARTS"]].index("finish")
    unlocked = rows["unlocked_rows"](decoded[rows["KEY_MODELS"]], parts)
    stray = [(i, parts[i - 1][finish]) for i in unlocked]
    check(len(parts) > 0 and not stray, f"the real section's {len(parts)} rows: {len(parts) - len(unlocked)} locked, "
          f"{len(unlocked)} unlocked (the first: {stray[:3]})")


def test_yard_link():
    """The derived ramp moved west until the yard lies west of the east tower's footprint (s5's v2 layout): the yard's
    link runs east from the yard's east edge, then north onto the tower's south walk, its pad over that walk; the walk
    reaches the yard and the yard's service stair, and every link check passes."""
    base = dict(SITE["S5_RAMP_FALLBACK"])
    v, _, _, _ = own_ramp(base)
    road = v["ServiceRoad"]
    line = road["legs"][-2]["y"]
    lowered = shifted(base, 0, line + road["half"] + road["sidewalk"] + SITE["YARD_SIZE"][1] / 2 - base["y0"])
    v, _, _, ctx = own_ramp(lowered)
    needle = SP["side_tower"](ctx, SP["SIDE_EAST"])
    x0 = min(p[0] for f in ctx.footprints() if f[SP["FP_NAME"]] == SP["TOWER_NAMES"][needle]
             for p in f[SP["FP_POINTS"]])
    opening = shifted(lowered, x0 - SITE["as_rect"](v["Yard"])[2] - geom.MIN_PIECE, 0)
    v, _, _, ctx = own_ramp(opening)
    with contextlib.redirect_stdout(io.StringIO()):
        mod, _, _, (_, s, o) = SITE["landscape"](ctx)
    yd = s.yard
    check(yd[2] < x0, f"the yard {yd} lies west of the east tower's footprint (x from {x0:.1f})")
    name = mod["YARD_LINK"]
    runs = {p[0]: p for p in o.paths}
    east, north = runs.get(name + "_east"), runs.get(name)
    check(not s.lost_links and east is not None and north is not None,
          f"the yard's link is built as an L (lost: {s.lost_links})")
    if east is None or north is None:
        return
    check(abs(east[3][0] - yd[2]) <= mod["JOINT"] + EPS and abs(east[4][0] - north[3][0] - east[1] / 2) < EPS,
          f"the east leg runs from the yard's east edge {yd[2]:.1f} to the north leg x {north[3][0]:.1f}")
    found = next(f for f in s.foundations if s.tower_of(f) == SP["TOWER_NAMES"][needle])
    walks = [(a, b) for n, _, _, a, b, _ in o.paths if n.startswith(mod["walk_prefix"](s.foundations.index(found)))]
    inset = mod["D"]["path"] / 2 + mod["D"]["pad"]
    spans = geom.lower_spans(found, walks, mod["JOINT"])
    check(any(lo + inset - EPS <= north[4][0] <= hi - inset + EPS for lo, hi in spans),
          f"the north leg lands at x {north[4][0]:.1f} with its pad on the tower's south walk {spans}")
    check(abs(s.yard_link_x - north[3][0]) < EPS, "the service heads' paths meet the north leg")
    walk = site_checks.check_walk(s, o)[0]
    check(walk[0], f"the walk reaches every target: {walk[1]}")
    links = site_checks.check_links(s)[0]
    check(links[0], f"the link check passes: {links[1]}")


def test_yard_link_lost():
    """With the tower's south walk west of the yard (beyond the road's last leg) the link isn't placed: recorded,
    and the link check fails naming it."""
    land = runpy.run_path(os.path.join(CONTEXT, "seoul_landscape.py"), run_name="notmain")
    tower = geom.box_poly((0.0, 0.0, 40.0, 40.0))
    walk = ((0.0, -6.0), (40.0, -6.0))
    s = types.SimpleNamespace(yard=(100.0, -100.0, 200.0, -10.0), foundations=[tower], lost_links=[])
    o = types.SimpleNamespace(paths=[(land["walk_prefix"](0) + "walk11", 12, "primary", *walk, 0.0)])
    with contextlib.redirect_stdout(io.StringIO()) as printed:
        land["yard_link"](s, o, tower)
    name = land["YARD_LINK"]
    check([n for n, _ in s.lost_links] == [name] and len(o.paths) == 1, f"the lost link is recorded ({s.lost_links})")
    check("WARN" in printed.getvalue() and name in printed.getvalue(), "the lost link prints a WARN line naming it")
    ok, msg = site_checks.check_links(s)[0]
    check(not ok and name in msg, f"the link check fails naming it: {msg}")
    check(geom.nearest_in([(0.0, 10.0), (50.0, 60.0)], 40.0, 2.0) == 52.0, "nearest_in picks the nearer span, inset")
    check(geom.nearest_in([(0.0, 3.0)], 1.0, 2.0) is None, "nearest_in skips a span shorter than twice the inset")


def test_head_on_road():
    """A service head opening on the road's last leg's band (pure): dead_end_bands ends that band two joints short of
    the head's box and keeps the rest of the road whole; no head leaves the road one box; a head across the roadway
    leaves it whole with a WARN. door_face keeps s5's face where its door clears every owner, else takes the walled
    face toward the yard (E before N here) and names what sent it off; none clear: None."""
    joint, wall, frame = base.JOINT, base.D["wall"], base.D["frame"]
    half, side = 11.0, 8.0                                   # a roadway's half width and its band beside it
    line, start, end = 100.0, 0.0, 200.0                     # the leg along y, north to its dead end
    road = (line - half - side, start, line + half + side, end)
    opening = (line + half + 1.0, end, line + half + 11.0, end + 40.0)
    head = (opening[0] - wall, opening[1] - wall, opening[2] + wall, opening[3] + wall)
    leg = ((line, start), (line, end))
    with contextlib.redirect_stdout(io.StringIO()) as printed:
        boxes = base.dead_end_bands(road, leg, half, [head])
    want = [(road[0], start, line + half, end), (line + half, start, road[2], head[1] - 2 * joint)]
    check(len(boxes) == 2 and all(abs(a - b) < EPS for p, q in zip(boxes, want) for a, b in zip(p, q)),
          f"dead_end_bands: the band beside the head ends two joints short of it, the rest whole ({boxes})")
    check(not geom.overlap(geom.box_poly(boxes[-1]), geom.box_poly(head), joint)
          and not geom.overlap(geom.box_poly(boxes[0]), geom.box_poly(head)),
          "dead_end_bands: the band keeps a joint off the head, the roadway only meets its edge")
    check(printed.getvalue() == "", "dead_end_bands: a band trimmed prints no WARN")
    land = runpy.run_path(os.path.join(CONTEXT, "seoul_landscape.py"), run_name="notmain")
    for shift in (-489.6, -490.6, end):   # the band's grown end and the head's meet up to rounding (s1-site3's figures)
        dy = shift - head[1]
        flush = [(b[0], b[1] + dy, b[2], b[3] + dy) for b in boxes]
        site = types.SimpleNamespace(bounds=(road[0], shift - 100.0, road[2], shift + 100.0), district_boxes=flush,
                                     block_boxes=[(head[0], head[1] + dy, head[2], head[3] + dy)], east=None)
        rows = land["lawn_rows"](site)
        check(all(yb - ya > geom.BAND_EPS for ya, yb in rows), f"lawn_rows: the band's and the head's edges give one "
              f"break, no sliver row (head at y {shift})")
    check(base.dead_end_bands(road, leg, half, []) == [road], "dead_end_bands: no head leaves the road whole")
    across = (line, end - side, line + half + side / 2, end + side)   # over the roadway's end and the band
    with contextlib.redirect_stdout(io.StringIO()) as printed:
        whole = base.dead_end_bands(road, leg, half, [across])
    check(whole == [road] and "WARN" in printed.getvalue(), "dead_end_bands: a head on the roadway leaves the road "
          "whole and WARNs")
    sides = [0, 1, 2, 3]
    yard = (line + half + side, start, line + 200.0, end - wall)
    toward = ((yard[0] + yard[2]) / 2, (yard[1] + yard[3]) / 2)
    keep_off = [("band", geom.box_poly(b)) for b in boxes]
    face, blocker = base.door_face(head, opening, sides, "S", keep_off, toward)
    check(face == "E" and blocker == "band", f"door_face: a south door over the band moves east, toward the yard "
          f"({face}, {blocker})")
    face, blocker = base.door_face(head, opening, sides, "S", [], toward)
    check((face, blocker) == ("S", None), "door_face: s5's face where its door clears every owner")
    rect = base.door_rect(head, opening, "E")
    check(abs(rect[2] - head[2] - frame) < EPS and abs(rect[0] - opening[2]) < EPS,
          f"door_rect: an east door runs from the opening through its wall over the kerb ({rect})")
    everywhere = [("all", geom.box_poly(geom.grow_box(head, 2 * frame)))]
    check(base.door_face(head, opening, sides, "S", everywhere, toward) == (None, "all"),
          "door_face: None when no walled face clears the owners")


def test_head_on_road_site():
    """The yard service stair's opening on the road's last leg's band edge, as s5 places it beside the ramp (its west
    edge on the ramp's east edge, its south edge on the ramp's head): no Site part overlaps another owner, the
    head's door moves off the band (a WARN) and is reachable over paving, and no door is lost."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    ramp, _ = SITE["ramp"](ctx)
    with contextlib.redirect_stdout(io.StringIO()):
        v = SITE["district"](ctx, ctx.district()["SITE_PROFILE"])
    leg = v["ServiceRoad"]["legs"][-1]
    road = v["ServiceRoad"]
    w, d = SITE["YARD_STAIR_SIZE"]
    stair = dict(name=SITE["YARD_STAIR"], x0=ramp["x1"], y0=leg["y"], x1=ramp["x1"] + w, y1=leg["y"] + d,
                 **{SITE["DOOR_KEY"]: "S"})
    others = [o for o in ctx.plate_openings() if o.get("name") != SITE["YARD_STAIR"]]
    ctx.plate_openings = lambda: [dict(o) for o in others] + [dict(stair)]
    check(stair["x0"] < leg["x"] + road["half"] + road["sidewalk"], "the stair's opening lies over the road's band")
    with contextlib.redirect_stdout(io.StringIO()) as printed:
        mod, _, _, (t, s, o) = SITE["landscape"](ctx)
    head = next((h for h in s.heads if h["name"] == SITE["YARD_STAIR"]), None)
    check(head is not None, "the yard service stair's head is built")
    if head is None:
        return
    check(head["door"] != "S" and f"{SITE['YARD_STAIR']}'s door opens {head['door']}" in printed.getvalue(),
          f"the head's door moves off the band with a WARN ({head['door']})")
    rd = SP["ROWS"]["reader"](t)
    polys = [(i, geom.convex_hull([(x, y) for x, y, _ in rd.corners(i)])) for i in range(1, rd.count() + 1)]
    owners = site_checks.check_owners(s, rd, polys, t)[0]
    check(owners[0], f"no Site part overlaps another owner: {owners[1]}")
    check(not s.lost_doors, f"no head's door is lost ({s.lost_doors})")
    walk = site_checks.check_walk(s, o)[0]
    check(walk[0], f"the walk reaches the head's door: {walk[1]}")
    check(any(p[0] == f"{SITE['YARD_STAIR']} path" for p in o.paths), "the head's path to the yard is built")



def plaza_head(ctx, name):
    """A synthetic s5 opening for the north-east service stair (s1's fallback copy of s5's size, walls_in: no door
    face given) on the plaza: centred midway across the ring on an exit's bearing, moved off its band by the band's
    half width, the head's wall, its kerb and a joint past the opening's half extent across the bearing, to the side
    farther from the towers' footprints. Returns (opening, the exit's route id)."""
    size = next(o for o in SITE["S5_OPENINGS_FALLBACK"] if o["name"] == name)
    w, d = size["x1"] - size["x0"], size["y1"] - size["y0"]
    cx, cy, drum = ctx.root.x, ctx.root.y, SITE["drum_radius"](ctx)
    cut = next(c for c in SITE["district"](ctx, ctx.district()["SITE_PROFILE"])["PlateCuts"]
               if c["x0"] <= cx <= c["x1"] and c["y0"] <= cy <= c["y1"])
    towers = [f[SP["FP_POINTS"]] for f in ctx.footprints() if f[SP["FP_PART"]] == SP["PART_TOWER"]]
    rr = (drum + base.D["plaza_r"]) / 2
    best = None
    for thr, route in zip(ctx.role("exit_threshold"), ctx.role("exit_route")):
        tx, ty = ctx.outline(thr)[0]
        ang = math.atan2(ty - cy, tx - cx)
        n = (-math.sin(ang), math.cos(ang))
        across = (abs(n[0]) * w + abs(n[1]) * d) / 2 + base.D["wall"] + base.D["frame"] + base.JOINT
        off = ctx.studs(route["geometry"]["width_m"]) / 2 + base.D["exit_band_out"] + across
        for sg in (-1, 1):
            px, py = cx + rr * math.cos(ang) + sg * off * n[0], cy + rr * math.sin(ang) + sg * off * n[1]
            box = (px - w / 2, py - d / 2, px + w / 2, py + d / 2)
            inside = cut["x0"] <= box[0] and box[2] <= cut["x1"] and cut["y0"] <= box[1] and box[3] <= cut["y1"]
            gap = min(geom.dist_pt_poly((px, py), f) for f in towers)
            if inside and (best is None or gap > best[0]):
                best = (gap, dict(name=name, x0=box[0], y0=box[1], x1=box[2], y1=box[3]), route["id"])
    return (None, None) if best is None else best[1:]


def test_head_on_plaza_site():
    """The north-east service stair's opening on the plaza inside the drum's plate cut, beside an exit's band (s5's
    walls_in outline, plaza_head): its head is built with walls all round, no Site part overlaps another owner, the
    cut is closed from below (the bed cut round the head under its kerb at any angle, the head's walls on the plate),
    every exit is paved across the plaza and the head's door is reachable."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    name = next(h for h in SITE["HEADS"] if h != SITE["YARD_STAIR"])
    with contextlib.redirect_stdout(io.StringIO()):
        stair, exit_id = plaza_head(ctx, name)
    check(stair is not None, "plaza_head: an opening beside an exit fits inside the drum's plate cut")
    if stair is None:
        return
    r = math.dist(((stair["x0"] + stair["x1"]) / 2, (stair["y0"] + stair["y1"]) / 2), (ctx.root.x, ctx.root.y))
    check(SITE["drum_radius"](ctx) < r < base.D["plaza_r"], f"the opening lies on the plaza (r {r:.1f})")
    others = [o for o in ctx.plate_openings() if o.get("name") != name]
    ctx.plate_openings = lambda: [dict(o) for o in others] + [dict(stair)]
    with contextlib.redirect_stdout(io.StringIO()):
        mod, _, _, (t, s, o) = SITE["landscape"](ctx)
    head = next((h for h in s.heads if h["name"] == name), None)
    check(head is not None and head["walls"] == [0, 1, 2, 3], f"the head beside {exit_id} is built, walled all round")
    rd = SP["ROWS"]["reader"](t)
    polys = [(i, geom.convex_hull([(x, y) for x, y, _ in rd.corners(i)])) for i in range(1, rd.count() + 1)]
    owners = site_checks.check_owners(s, rd, polys, t)[0]
    check(owners[0], f"no Site part overlaps another owner: {owners[1]}")
    under = [c for c in site_checks.check_underside(s, o, t) if not c[0]]
    check(not under, f"every plate cut is closed from below round the head: {under}")
    routes = [c for c in site_checks.check_routes(s, o) if not c[0]]
    check(not routes, f"every exit is paved across the plaza beside the head: {routes}")
    walk = site_checks.check_walk(s, o)[0]
    check(walk[0], f"the walk reaches the head's door: {walk[1]}")


def span_head(span, owners):
    """(the head after Site.fit_head, what it printed): a head walled all round over a 30 by 20 opening with s5's W
    door on span (None: none), fitted against owners (name, polygon) with the yard far east."""
    wall = base.D["wall"]
    opening = (0.0, 0.0, 30.0, 20.0)
    box = (opening[0] - wall, opening[1] - wall, opening[2] + wall, opening[3] + wall)
    head = dict(name="Span head", box=box, opening=opening, walls=[0, 1, 2, 3], eaves=[], door="W", span=span)
    site = types.SimpleNamespace(owners=lambda: owners, yard=(box[2] + 100.0, -50.0, box[2] + 200.0, 50.0),
                                 lost_doors=[])
    with contextlib.redirect_stdout(io.StringIO()) as printed:
        base.Site.fit_head(site, head)
    return head, printed.getvalue()


def test_door_span():
    """s5's door span: door_span reads it (None when absent or both 0); a span clear of every owner keeps the door on
    it (door_rect, walls_round's gap and the walk's target there, no WARN); no span leaves the door centred; a span
    that meets an owner, or runs past the opening's side, falls back to the centred door with a WARN naming it."""
    keys = base.OPENING_DOOR_FROM, base.OPENING_DOOR_TO
    check(base.door_span({}) is None and base.door_span(dict(zip(keys, (0, 0)))) is None,
          "door_span: no span when absent or both 0")
    check(base.door_span(dict(zip(keys, (12, 18)))) == (12.0, 18.0), "door_span: s5's span read as (from, to)")
    land = runpy.run_path(os.path.join(CONTEXT, "seoul_landscape.py"), run_name="notmain")
    door, frame = base.D["door"], base.D["frame"]
    span = (12.0, 18.0)                                   # along the opening's 20-long W side, off its middle
    head, printed = span_head(span, [])
    check(head["span"] == span and head["door"] == "W" and "WARN" not in printed,
          f"a span clear of every owner keeps the door on it, no WARN ({head['span']}, {printed!r})")
    rect = base.door_rect(head["box"], head["opening"], "W", head["span"])
    check((rect[1], rect[3]) == span and abs(rect[0] - (head["box"][0] - frame)) < EPS,
          f"door_rect: the door on the span, through the wall over the kerb ({rect})")
    check(abs(base.head_door_point(head, 0)[1] - sum(span) / 2) < EPS, "the walk's target is the span's middle")
    out = land["walls_round"](LawnOut(), head["box"], head["opening"], head["walls"], base.D["pavilion_h"], "W", [],
                              None, head["span"])
    check(out[2:] == span, f"walls_round: the door's gap is s5's span ({out})")
    head, printed = span_head(None, [])
    mid = (head["opening"][1] + head["opening"][3]) / 2
    out = land["walls_round"](LawnOut(), head["box"], head["opening"], head["walls"], base.D["pavilion_h"], "W", [],
                              None, head["span"])
    check(head["door"] == "W" and "WARN" not in printed and out[2:] == (mid - door / 2, mid + door / 2),
          f"no span: the door centred on s5's face ({out})")
    blocked = (14.0, 19.5)                                # an owner beside it stands off the centred door
    owner = geom.box_poly((-10.0, blocked[0] + 1.0, -base.D["wall"] - base.JOINT, 25.0))
    head, printed = span_head(blocked, [("an owner", owner)])
    check(head["span"] is None and head["door"] == "W" and "door span W 14.0 to 19.5" in printed
          and "an owner" in printed, f"a span meeting an owner: the centred door with a WARN naming it ({printed!r})")
    head, printed = span_head((15.0, 25.0), [])
    check(head["span"] is None and "door span W 15.0 to 25.0" in printed and "past the opening's side" in printed,
          f"a span past the opening's side: the centred door with a WARN naming it ({printed!r})")


def link_site(parts, cy=0.0, cx=500.0):
    """A stand-in Site for link_line: the root at (cx, cy), a tower's convex pieces."""
    s = types.SimpleNamespace(cx=cx, cy=cy, foundation_parts=[parts])
    s.circle_x = lambda y, r: cx - math.sqrt(max(0.0, r * r - (y - cy) ** 2))
    return s


def test_link_line():
    """A boulevard's link (seoul_landscape.link_line): link off its walk with no tower over its run; nearer, so its
    half width, a walk and two joints stand between it and a tower's footprint over the run, on either side; and the
    link check fails, naming it, where no room is left between the walk and the tower."""
    land = runpy.run_path(os.path.join(CONTEXT, "seoul_landscape.py"), run_name="notmain")
    D, J = land["D"], land["JOINT"]
    gap = D["primary"] / 2 + D["walk"] + 2 * J
    edge = 10.0
    far = edge + D["link"]
    yl = land["link_line"](link_site([]), 1, edge, 0.0)
    check(abs(yl - far) < EPS, f"no tower: the link runs link {D['link']} off its walk (y {yl})")
    low = far - 20.0                       # a tower's footprint whose south face crosses the link's line
    tower = geom.box_poly((-50.0, low, 2000.0, low + 200.0))
    yl = land["link_line"](link_site([tower]), 1, edge, 0.0)
    check(abs(yl - (low - gap)) < EPS, f"a tower over the run: the link at its face less {gap} (y {yl})")
    south = geom.box_poly((-50.0, -low - 200.0, 2000.0, -low))
    yl = land["link_line"](link_site([south]), -1, -edge, 0.0)
    check(abs(yl - (-low + gap)) < EPS, f"the south link mirrors it (y {yl})")
    off = geom.box_poly((5000.0, low, 5100.0, low + 200.0))
    yl = land["link_line"](link_site([off]), 1, edge, 0.0)
    check(abs(yl - far) < EPS, f"a tower past the run's end leaves it (y {yl})")


def test_east_ground():
    """The ground's run east (district_plan.g_plate_east): none where the east-most footprint stands its setback and
    east_lawn inside the plate's edge; east to that footprint's edge plus both across its y range grown by both where
    it stands past it, tiled with the plate. The Site's grounds (Site.inside, east_x1) take it in, the seam included."""
    dp = runpy.run_path(os.path.join(CONTEXT, "district_plan.py"), run_name="notmain")
    fn = dp["g_plate_east"]
    plate = dp["grow"](dp["g_district_bounds"](), dp["G"]["reach"])
    reach = dp["SETBACK"] + dp["G"]["east_lawn"]
    site_v = fn.__globals__["SITE"]

    def east_with(box):
        pts = [list(q) for q in geom.box_poly(box)]
        fps = [{SP["FP_NAME"]: "T", SP["FP_PART"]: SP["PART_TOWER"], SP["FP_POINTS"]: pts}]
        fn.__globals__["SITE"] = dict(site_v, **{SP["FOOTPRINTS_KEY"]: fps})
        try:
            return fn(), len(dp["g_plate_tiles"]())
        finally:
            fn.__globals__["SITE"] = site_v
    inside, n_in = east_with((plate[2] - reach - 100.0, -50.0, plate[2] - reach, 50.0))
    check(inside is None, f"a tower its setback and east_lawn inside the plate's edge: no run east ({inside})")
    out, n_out = east_with((plate[2] - 100.0, -60.0, plate[2] + 300.0, 40.0))
    want = (plate[2], -60.0 - reach, plate[2] + 300.0 + reach, 40.0 + reach)
    check(out is not None and all(abs(a - b) < EPS for a, b in zip(out, want)),
          f"a tower past the plate's edge: the run east {out} is {want}")
    check(n_out == n_in + 1, f"the run east is tiled with the plate ({n_in} then {n_out} tiles)")
    s = types.SimpleNamespace(bounds=(0.0, -100.0, 100.0, 100.0), east=(100.0, -20.0, 150.0, 30.0))
    inside_fn, x1_fn = base.Site.inside, base.Site.east_x1
    check(inside_fn(s, (140.0, 0.0)) and inside_fn(s, (100.0, 25.0), 4.0) and not inside_fn(s, (140.0, 50.0)),
          "Site.inside takes the run east in, across the seam, and nothing beside it")
    check(x1_fn(s, -10.0, 10.0) == 150.0 and x1_fn(s, 20.0, 40.0) == 100.0,
          "Site.east_x1 is the run's east edge within its y range, else the bounds'")


def ne_opening(at):
    """(s5's north-east service stair's plate opening, what the layout printed, its passage's corridor names) with its
    preferred head corner at: the Below layout built afresh (its process memo set aside, then restored)."""
    import seoul_below_layout as lay
    import seoul_below_service as svc
    import seoul_memo as memo
    kept, held = svc.NE_SERVICE_AT, dict(memo.PROCESS)
    for key in [k for k in memo.PROCESS if k[0] == lay.LAYOUT_MEMO]:
        del memo.PROCESS[key]
    svc.NE_SERVICE_AT = at
    try:
        objects, constants, _ = SP["load_archive"]()
        ctx = SP["Ctx"](objects, constants)
        with contextlib.redirect_stdout(io.StringIO()) as printed:
            found = [o for o in ctx.plate_openings() if o.get("name") == SITE["HEADS"][0]]
        built = lay.layout(ctx)
        passage = [c["name"] for c in built.corridors if c["name"].startswith(svc.NE_PASSAGE)]
    finally:
        svc.NE_SERVICE_AT = kept
        memo.PROCESS.clear()
        memo.PROCESS.update(held)
    return (found[0] if len(found) == 1 else None), printed.getvalue(), passage


def test_ne_stair():
    """s5's north-east service stair (seoul_below_service.ne_service): at its preferred head corner where it fits there
    (driven at the corner the outward search finds), else at the search's place with a WARN naming the corner; at
    NE_SERVICE_AT, where Stair L1-L2 A's reservation stands across the straight passage, there with the passage in
    three legs round it."""
    import seoul_below_service as svc
    at, printed, passage = ne_opening(svc.NE_SERVICE_AT)
    check(at is not None and abs(at["x0"] - svc.NE_SERVICE_AT[0]) < 1e-3 and abs(at["y0"] - svc.NE_SERVICE_AT[1])
          < 1e-3 and "searching" not in printed, f"at NE_SERVICE_AT {svc.NE_SERVICE_AT}: the opening there ({at})")
    check(passage == [f"{svc.NE_PASSAGE} leg {i}" for i in (1, 2, 3)],
          f"at NE_SERVICE_AT the straight passage meets Stair L1-L2 A: three legs round it ({passage})")
    searched, printed, _ = ne_opening((-1e4, -1e4))     # a corner nowhere near the plaza: the search places it
    check(searched is not None and "searching out from A" in printed,
          f"a preferred corner that doesn't fit: the search places it, with a WARN ({searched})")
    if searched is None:
        return
    corner = (searched["x0"], searched["y0"])
    placed, printed, _ = ne_opening(corner)
    check(placed is not None and abs(placed["x0"] - corner[0]) < 1e-3 and abs(placed["y0"] - corner[1]) < 1e-3
          and "searching" not in printed, f"a preferred corner that fits {corner}: the opening there ({placed})")
    check(isinstance(svc.NE_SERVICE_AT, tuple) and len(svc.NE_SERVICE_AT) == 2, "NE_SERVICE_AT is a plan corner")


def main():
    test_centroid()
    test_landmarks()
    test_locks(test_promenade())
    test_concave()
    test_protocol()
    test_reflex_corner()
    test_band_touch()
    test_ramp()
    test_ramp_derived()
    test_yard_link_lost()
    test_yard_link()
    test_head_on_road()
    test_head_on_road_site()
    test_head_on_plaza_site()
    test_door_span()
    test_link_line()
    test_east_ground()
    test_ne_stair()
    if failures:
        print(f"{len(failures)} FAILED")
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
