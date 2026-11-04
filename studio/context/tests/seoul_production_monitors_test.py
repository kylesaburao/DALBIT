#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_monitors.py's pure part on mock wells: gap between convex polygons
(apart, touching, overlapping, crossed, turned), a monitor clear of every well left exactly at its archive point, a
monitor in a well centred on its axis moved the tie's way, one in a well off its axis moved the nearer way, each moved
monitor on its ring and height, clear of every well by keep after rounding, and no nearer clear angle; the rows' shape
and order; and a ring with no clear angle refused. Prints a FAIL line per failed check and one DONE line, and exits
nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_monitors_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_production_monitors as mon  # noqa: E402

TOL = 1e-9
PRECISION = 3
RESOLUTION = 10.0 ** -PRECISION
CENTRE = (10.0, -20.0)
R = 100.0
Z = 17.0
SIDE = 2.0
KEEP = 5.0
failures = []


def check(name, ok, detail=""):
    if not ok:
        failures.append(name)
        print("FAIL %s %s" % (name, detail))


def box(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def at(angle):
    a = math.radians(angle)
    return (CENTRE[0] + R * math.cos(a), CENTRE[1] + R * math.sin(a), Z)


def azimuth(p):
    return math.degrees(math.atan2(p[1] - CENTRE[1], p[0] - CENTRE[0])) % 360


def ring(p):
    return math.hypot(p[0] - CENTRE[0], p[1] - CENTRE[1])


def test_gap():
    a = box(0, 0, 2, 2)
    check("gap: squares 3 apart", abs(mon.gap(a, box(5, 0, 7, 2)) - 3) < TOL)
    check("gap: corner to corner", abs(mon.gap(a, box(5, 6, 7, 8)) - 5) < TOL)
    check("gap: touching", mon.gap(a, box(2, 0, 4, 2)) < TOL)
    check("gap: overlapping", mon.gap(a, box(1, 1, 3, 3)) == 0)
    check("gap: crossed, no corner inside the other", mon.gap(box(-1, 0.5, 3, 1.5), box(0.5, -1, 1.5, 3)) == 0)
    diamond = [(6, 1), (7, 0), (8, 1), (7, 2)]
    check("gap: a turned square's corner to a face", abs(mon.gap(a, diamond) - 4) < TOL)
    check("gap: either order", abs(mon.gap(diamond, a) - mon.gap(a, diamond)) < TOL)


def wells():
    """A well centred on the 90-degree axis (a tie) and one off the 0-degree axis, reaching further counter-clockwise."""
    top = at(90)
    right = at(0)
    return [box(top[0] - 10, top[1] - 2, top[0] + 10, top[1] + 4),
            box(right[0] - 2, right[1] - 3, right[0] + 4, right[1] + 20)]


def test_place():
    points = [dict(Id="mock.monitor.%03d" % (n + 1), Position=at(a)) for n, a in enumerate((0, 90, 180, 270))]
    w = wells()
    rows = mon.place(points, CENTRE, SIDE, w, KEEP, PRECISION)
    check("rows in the given order", [r["Id"] for r in rows] == [p["Id"] for p in points])
    check("rows share one shape", all(tuple(r) == mon.ROW_KEYS for r in rows))
    check("moved: the two in a well's keep-out", [r["Moved"] for r in rows] == [True, True, False, False])
    for r, p in zip(rows, points):
        archive = tuple(round(c, PRECISION) for c in p["Position"])
        check("%s: Archive the archive point" % r["Id"], r["Archive"] == archive, repr(r["Archive"]))
        if not r["Moved"]:
            check("%s: unmoved at its archive point" % r["Id"], r["Position"] == archive, repr(r["Position"]))
            continue
        q = r["Position"]
        check("%s: on its ring" % r["Id"], abs(ring(q) - R) < RESOLUTION, repr(ring(q)))
        check("%s: at its height" % r["Id"], q[2] == Z)
        check("%s: clear of every well by keep, rounded" % r["Id"],
              all(mon.gap(mon.footprint(q, SIDE), x) >= KEEP for x in w))
        a0, a1 = azimuth(r["Archive"]), azimuth(q)
        back = a1 - math.copysign(math.degrees(10 * RESOLUTION / R), (a1 - a0 + 180) % 360 - 180)
        check("%s: no nearer clear angle" % r["Id"], mon.blocked(at(back), SIDE, w, KEEP))
    tie, off = azimuth(rows[1]["Position"]), azimuth(rows[0]["Position"])
    check("a well centred on the axis: moved the tie's way (counter-clockwise)", 90 < tie < 180, repr(tie))
    check("a well off the axis: moved the nearer way (clockwise)", 180 < off < 360, repr(off))


def test_refused():
    everywhere = [box(CENTRE[0] - 2 * R, CENTRE[1] - 2 * R, CENTRE[0] + 2 * R, CENTRE[1] + 2 * R)]
    try:
        mon.clear_angle(CENTRE, at(45), SIDE, everywhere, KEEP, RESOLUTION)
        check("a ring with no clear angle is refused", False)
    except ValueError:
        pass


def main():
    test_gap()
    test_place()
    test_refused()
    print("DONE seoul_production_monitors: %d failed" % len(failures))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
