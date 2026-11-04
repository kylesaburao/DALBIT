#!/usr/bin/env python3
"""Offline test of the Seoul site's tower handling (studio/context/seoul_site.py, seoul_landscape_geom.py and
seoul_plan.py's footprint protocol): the truck ramp's setback off the east tower (a WARN while the ramp is s1's
fallback copy of s5's figures, a FAIL once s5's own TruckRamp stands at the same rect), and concave footprints (a tower
clipped to the drum's line): point in polygon, distances, convex pieces, cuts, the protocol's validation and the walk's
reflex corners; and the towers' Root.landmarks: each tower's at its footprint's area centroid (seoul_towers' footprints)
or the archive's spot (the fallback), GUST north of the axis, SKY GATE south and NEEDLE east (answers 88 and 109),
and the north promenade's run ending over the east tower's area centroid.
Run from the repo root: python3 studio/context/tests/seoul_site_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
import contextlib
import io
import math
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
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


def ramp_case(own):
    """(checks, printed) of check_ramp on a fresh ctx: the fallback ramp (own False), or s5's TruckRamp at the
    fallback's rect among the plate openings (own True)."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    if own:
        opening = dict(SITE["S5_RAMP_FALLBACK"])
        ctx.plate_openings = lambda: [dict(opening)]
    v = SITE["district"](ctx, ctx.district()["SITE_PROFILE"])
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        results = SITE["check_ramp"](ctx, v)
    return results, out.getvalue(), ctx


def test_ramp():
    results, printed, ctx = ramp_case(own=False)
    setback = [r for r in results if SITE["RAMP_OPENING"] in r[1] and "off the east tower" in r[1]]
    gap = SITE["footprint_gap"](ctx, SITE["east_tower"](ctx), SITE["as_rect"](SITE["S5_RAMP_FALLBACK"]))
    check(gap < ctx.district()["SETBACK"], f"the fallback ramp overlaps the east tower's setback (gap {gap:.1f})")
    check(len(setback) == 1 and setback[0][0], "the fallback ramp's setback check passes")
    check(len(setback) == 1 and "WARN: on s1's fallback copy of s5's figures; becomes FAIL when s5's TruckRamp is "
          "present" in setback[0][1], "the fallback ramp's message says WARN and when it becomes a FAIL")
    check(WARN_LINE in printed, "the fallback ramp prints a WARN line")
    check(all(passed for passed, _ in results), "no ramp check fails on the fallback")
    results, printed, _ = ramp_case(own=True)
    setback = [r for r in results if SITE["RAMP_OPENING"] in r[1] and "off the east tower" in r[1]]
    check(len(setback) == 1 and not setback[0][0], "s5's TruckRamp at the same rect fails the setback check")
    check(len(setback) == 1 and setback[0][1].startswith("s5's TruckRamp") and "FAIL: s5's TruckRamp" in setback[0][1],
          "s5's TruckRamp's message says FAIL")
    check(WARN_LINE not in printed, "s5's TruckRamp prints no WARN line")
    near = SITE["ramp_setback"](False, (0, 0, 1, 1), 40.0, 30.0, "the east tower (X)")
    check(near == (True, near[1], False) and "WARN" not in near[1],
          "a ramp clear of the setback is neither WARN nor FAIL")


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
    the run's east end lies a path's half width and a pad past it."""
    objects, constants, _ = SP["load_archive"]()
    ctx = SP["Ctx"](objects, constants)
    mod, _, _, (_, site, _) = SITE["landscape"](ctx)
    east = SP["side_tower"](ctx, SP["SIDE_EAST"])
    polys = [f[SP["FP_POINTS"]] for f in ctx.footprints()
             if f[SP["FP_NAME"]] == SP["TOWER_NAMES"][east] and f[SP["FP_PART"]] == SP["PART_TOWER"]]
    want = fan_centroid(polys)[0]
    check(site.east_name == SP["TOWER_NAMES"][east], f"Site.east_name is the east tower ({site.east_name})")
    check(abs(site.east_x - want) < EPS, f"Site.east_x {site.east_x} is the east tower's area centroid x {want}")
    end = want + mod["D"]["path"] / 2 + mod["D"]["pad"]
    check(abs(site.north_run[1] - end) < EPS, f"the promenade's run ends at {site.north_run[1]}, over the east "
          f"tower's centre a path's half width and a pad on ({end})")


def main():
    test_centroid()
    test_landmarks()
    test_promenade()
    test_concave()
    test_protocol()
    test_reflex_corner()
    test_ramp()
    if failures:
        print(f"{len(failures)} FAILED")
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
