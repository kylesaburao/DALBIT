#!/usr/bin/env python3
"""Offline test of the Seoul site's tower handling (studio/context/seoul_site.py, seoul_landscape_geom.py and
seoul_plan.py's footprint protocol): the truck ramp's setback off the east tower (a WARN while the ramp is s1's
fallback copy of s5's figures, a FAIL once s5's own TruckRamp stands at the same rect), and concave footprints (a tower
clipped to the drum's line): point in polygon, distances, convex pieces, cuts, the protocol's validation and the walk's
reflex corners.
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


def main():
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
