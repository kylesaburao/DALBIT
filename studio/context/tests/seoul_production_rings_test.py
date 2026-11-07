#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_rings.py on the archive's ring proportions (metres): the thickened
section keeps its outer face and top, the house rings continue the outermost spacing with the production ring's
thickened section about their mids, the head angles and numbers, and a radial member trimmed to the faces of the bands
its ends stand in (either way round, an end in no band left alone), and the least gap between parts. Prints a FAIL line per failed check and one DONE
line, and exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_rings_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_production_rings as rings  # noqa: E402

TOL = 1e-9
# The archive's rings (inner, outer, z min, z max), metres
PRODUCTION = (26.25, 28.0, 31.5, 32.8)
SECONDARY = (19.6, 20.4, 31.7, 32.35)
HEADS = 48
failures = []


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def close(a, b):
    return all(abs(x - y) <= TOL for x, y in zip(a, b)) and len(a) == len(b)


def mid(r):
    return (r[0] + r[1]) / 2


def test_factor():
    check("THICKEN: brief 43's factor times THIN", rings.THICKEN == rings.BRIEF43_THICKEN * rings.THIN,
          repr(rings.THICKEN))


def test_thickened():
    inner, outer, z0, z1 = PRODUCTION
    width, under = rings.THICKEN * (outer - inner), z1 - rings.THICKEN * (z1 - z0)
    got = rings.thickened(*PRODUCTION, False)
    check("thickened: outer face and top kept, width and depth THICKEN times",
          close(got, (outer - width, outer, under, z1)), repr(got))
    got = rings.thickened(*PRODUCTION, True)
    check("thickened: inner face and top kept when keep_inner", close(got, (inner, inner + width, under, z1)),
          repr(got))


def test_new_rings():
    step = mid(PRODUCTION) - mid(SECONDARY)
    thick = rings.thickened(*PRODUCTION, True)
    mids = rings.new_mids(step, mid(thick))
    check("new_mids: NEW_RINGS of them", len(mids) == rings.NEW_RINGS, repr(mids))
    check("new_mids: the outermost spacing from the thickened production ring",
          close(mids, [mid(thick) + k * step for k in range(1, rings.NEW_RINGS + 1)]), repr(mids))
    width, depth = PRODUCTION[1] - PRODUCTION[0], PRODUCTION[3] - PRODUCTION[2]
    sec = rings.new_section(mids[0], width, depth, PRODUCTION[3])
    check("new_section: centred on its mid", abs(mid(sec) - mids[0]) <= TOL, repr(sec))
    check("new_section: the production ring's thickened section and top",
          close((sec[1] - sec[0], sec[3] - sec[2], sec[3]),
                (rings.THICKEN * width, rings.THICKEN * depth, PRODUCTION[3])), repr(sec))
    check("new_section: clear of the thickened production ring's outer face", sec[0] > thick[1], repr(sec))


def test_heads():
    angles = rings.head_angles(0.0, HEADS)
    check("head_angles: count, from first, a full turn / count apart",
          len(angles) == HEADS and angles[0] == 0.0 and abs(angles[1] - 360.0 / HEADS) <= TOL, repr(angles[:2]))
    first = rings.head_numbers(1, HEADS)
    second = rings.head_numbers(2, HEADS)
    check("head_numbers: ring 1 from NEW_HEAD_FIRST", first[0] == rings.NEW_HEAD_FIRST and len(first) == HEADS)
    check("head_numbers: ring 2 straight after ring 1", second[0] == first[-1] + 1 and len(second) == HEADS)
    check("head ids: the 072 numbering continued", rings.NEW_HEAD_ID % first[0] == "production.moving_head.073"
          and rings.NEW_HEAD_KEY % first[0] == "Head073")


def test_trimmed():
    centre = (0.0, 0.0)
    bands = [(19.0, 21.0), (25.0, 28.0)]
    a, b = (20.2, 0.0, 32.2), (27.1, 0.0, 32.2)
    na, nb = rings.trimmed(a, b, centre, bands)
    check("trimmed: the inner end to its band's outer face, the outer end to its band's inner face",
          close(na, (21.0, 0.0, 32.2)) and close(nb, (25.0, 0.0, 32.2)), repr((na, nb)))
    rb, ra = rings.trimmed(b, a, centre, bands)
    check("trimmed: either way round", close(ra, na) and close(rb, nb), repr((ra, rb)))
    u = (math.cos(1.0), math.sin(1.0))
    a2, b2 = (20.2 * u[0], 20.2 * u[1], 1.0), (27.1 * u[0], 27.1 * u[1], 2.0)
    na2, nb2 = rings.trimmed(a2, b2, centre, bands)
    check("trimmed: along a turned member, z interpolated",
          abs(math.hypot(na2[0], na2[1]) - 21.0) <= TOL and abs(math.hypot(nb2[0], nb2[1]) - 25.0) <= TOL
          and 1.0 < na2[2] < nb2[2] < 2.0, repr((na2, nb2)))
    free = rings.trimmed((22.0, 0.0, 0.0), (27.1, 0.0, 0.0), centre, bands)
    check("trimmed: an end in no band stays", close(free[0], (22.0, 0.0, 0.0)) and close(free[1], (25.0, 0.0, 0.0)),
          repr(free))


def cube(x, y, z, h=0.5):
    return [(x + a * h, y + b * h, z + c * h) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]


def test_least_gap():
    centre = (0.0, 0.0)
    parts = [cube(10.0, 0.0, 0.0), cube(0.0, 10.0, 0.0)]
    others = [("far", cube(30.0, 0.0, 0.0)), ("near", cube(13.0, 0.0, 0.0)), ("above", cube(0.0, 10.0, 4.0))]
    d, oid = rings.least_gap(parts, others, centre, 10.0)
    check("least_gap: the nearest other and its distance", oid == "near" and abs(d - 2.0) <= 1e-6, repr((d, oid)))
    d, oid = rings.least_gap(parts, [("far", cube(30.0, 0.0, 0.0))], centre, 10.0)
    check("least_gap: none within reach", d == math.inf and oid == "", repr((d, oid)))
    d, oid = rings.least_gap(parts, [("touch", cube(10.5, 0.0, 0.0))], centre, 10.0)
    check("least_gap: overlapping parts at 0", d == 0.0 and oid == "touch", repr((d, oid)))


def main():
    test_factor()
    test_thickened()
    test_least_gap()
    test_new_rings()
    test_heads()
    test_trimmed()
    print("DONE seoul_production_rings: %d failed" % len(failures))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
