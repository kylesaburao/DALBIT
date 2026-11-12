#!/usr/bin/env python3
"""The stadium's outer envelope as the towers keep out of it (studio/context/seoul_towers_stadium.py), offline on a
fake stadium: a square drum and a domed roof over part of it. Each check names the failure it catches. Run from the repo
root:
    python3 studio/context/tests/seoul_towers_stadium_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_towers_stadium as STAD  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

TOL = 1e-9                     # float agreement
# the fake stadium: a drum DRUM_HALF either side of the origin; a roof over the disc ROOF_R about the origin, its S
# DOME_TOP at the origin falling as DOME_FALL r^2 (cross-curved, so its top skin's highest across a strip is off the
# strip's middle line near the edge), skin SKIN, depth DEPTH, the drum's top DRUM_TOP, the street at 0
DRUM_HALF, ROOF_R, DOME_TOP, DOME_FALL, SKIN, DEPTH, DRUM_TOP = 100.0, 140.0, 150.0, 0.002, 1.3, 16.0, 67.0
# a strip (a fin) from the roof's edge toward the origin along -x, HALF wide each side, its runs from Q0 to Q1
ORIGIN, NORMAL, ACROSS, HALF, Q0, Q1 = (150.0, 0.0), (-1.0, 0.0), (0.0, -1.0), 60.0, -5.0, 140.0
SAMPLES = 141                  # runs sampled along the strip, and points across it (odd: its middle line among them)


def stadium():
    d = DRUM_HALF
    return STAD.Stadium(((-d, -d), (d, -d), (d, d), (-d, d)), lambda x, y: math.hypot(x, y) <= ROOF_R,
                        lambda x, y: DOME_TOP - DOME_FALL * (x * x + y * y), SKIN, DEPTH, DRUM_TOP, 0.0,
                        DOME_TOP + SKIN, (-ROOF_R, -ROOF_R, ROOF_R, ROOF_R))


def check_depth():
    """Catches the volume read wrong: a point in the drum under the roof's top skin, or in the roof's slab outside the
    drum, read as outside; a point over the top skin, under the slab outside the drum, or outside both, read as inside;
    the drum's ceiling outside the roof's plan not the drum's top."""
    st = stadium()
    top = DOME_TOP - DOME_FALL * 120.0 ** 2 + SKIN
    inside = [(0.0, 0.0, 10.0), (50.0, 0.0, 140.0), (120.0, 0.0, top - 1.0)]
    outside = [(0.0, 0.0, DOME_TOP + SKIN + 1.0), (120.0, 0.0, top - SKIN - DEPTH - 1.0), (120.0, 0.0, top + 1.0),
               (150.0, 0.0, 100.0), (0.0, 0.0, -1.0)]
    corner = (99.0, 99.0)   # in the drum, outside the roof's plan (r 140.0 < 140.007)
    ins = [STAD.depth_in(st, p) for p in inside]
    outs = [STAD.depth_in(st, p) for p in outside]
    ceiling = STAD.ceiling(st, (99.5, 99.5))
    return min(ins) > 0 and max(outs) <= 0 and abs(ceiling - DRUM_TOP) <= TOL and STAD.top(st, corner) is None, (
        "inside points read %s, outside points %s, the drum's ceiling past the roof's plan %.1f"
        % (["%.2f" % v for v in ins], ["%.2f" % v for v in outs], ceiling))


def check_strip_reach():
    """Catches the drum's reach into a strip taken at its middle only (a polygon corner inside the strip, or an edge
    crossing its side, nearer the face): the least run over the polygon cut to the strip."""
    d = DRUM_HALF
    diamond = ((d, 0.0), (0.0, d), (-d, 0.0), (0.0, -d))
    got = STAD.strip_reach(diamond, ORIGIN, NORMAL, ACROSS, HALF)
    square = STAD.strip_reach(stadium().drum, ORIGIN, NORMAL, ACROSS, HALF)
    off = STAD.strip_reach(diamond, (ORIGIN[0], 3 * d), NORMAL, ACROSS, HALF)
    want = ORIGIN[0] - d, ORIGIN[0] - d
    return abs(got - want[0]) <= TOL and abs(square - want[1]) <= TOL and off is None, (
        "the strip meets a diamond's corner at run %.3f and a square's face at %.3f (%s), misses one off it (%s)"
        % (got, square, want, off))


def check_foot():
    """Catches the sloped foot off the roof's top skin: under it by more than SET anywhere across the strip, standing
    more than twice SET over the highest top skin across it, falling as the run rises, or not held flat outside the
    roof's plan."""
    st = stadium()
    foot = STAD.foot(st, ORIGIN, NORMAL, ACROSS, HALF, Q0, Q1, TV.SET)

    def at(q):
        if q <= foot[0][0]:
            return foot[0][1]
        for (qa, za), (qb, zb) in zip(foot, foot[1:]):
            if q <= qb:
                return za + (zb - za) * (q - qa) / (qb - qa)
        return foot[-1][1]

    under, over = 0.0, 0.0
    for i in range(SAMPLES):
        q = Q0 + (Q1 - Q0) * i / (SAMPLES - 1)
        tops = []
        for j in range(SAMPLES):
            t = -HALF + 2 * HALF * j / (SAMPLES - 1)
            top = STAD.top(st, (ORIGIN[0] + NORMAL[0] * q + ACROSS[0] * t, ORIGIN[1] + NORMAL[1] * q + ACROSS[1] * t))
            if top is not None:
                tops.append(top)
        if tops:
            under = max(under, max(tops) - at(q))
            over = max(over, at(q) - max(tops))
    rising = all(b[0] > a[0] and b[1] >= a[1] for a, b in zip(foot, foot[1:]))
    flat = foot[0][0] == Q0 and foot[0][1] == foot[1][1]
    return under <= TV.SET and over <= 2 * TV.SET + TOL and rising and flat, (
        "the foot (%d stations) at most %.4f under the top skin across the strip (SET %g) and %.4f over its highest, "
        "rising %s, flat outside the roof's plan %s" % (len(foot), under, TV.SET, over, rising, flat))


def check_no_roof():
    """Catches a foot given for a strip the roof's plan never reaches."""
    st = stadium()
    far = STAD.foot(st, (1000.0, 0.0), NORMAL, ACROSS, HALF, 0.0, 10.0, TV.SET)
    return far == (), "no foot where the roof doesn't reach (%r)" % (far,)


def main():
    results = [check_depth(), check_strip_reach(), check_foot(), check_no_roof()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
