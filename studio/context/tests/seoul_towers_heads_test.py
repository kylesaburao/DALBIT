#!/usr/bin/env python3
"""The gallery heads' geometry (studio/context/seoul_towers_heads.py) on its own: slab_minus covers a slab less turned
and aligned holes exactly with no part over a hole, overlap and band_rects agree with simple cases, and route finds the
free width. Run from the repo root:
    python3 studio/context/tests/seoul_towers_heads_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import random
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towers_heads as TH  # noqa: E402

SEED = 7              # the test's own random holes, fixed
CASES = 100           # random slabs
SLAB = (0.0, 120.0, -28.0, 28.0)   # u0, u1, v0, v1: about a gallery's floor
FINISH = SR.FINISH_PALETTE + "Stone"
TOL = 1e-6


class Plain:
    """A frame whose u, v are plan x, y (yaw 0)."""

    yaw = 0.0

    def plan(self, u, v):
        return (u, v)

    def uv(self, p):
        return (p[0], p[1])

    def box(self, rows, u0, u1, v0, v1, z0, z1, **kw):
        return rows.box((u0 + u1) / 2, (v0 + v1) / 2, (z0 + z1) / 2, u1 - u0, v1 - v0, z1 - z0, self.yaw, **kw)


def turned_rect(rng):
    cx, cy = rng.uniform(10, 110), rng.uniform(-30, 30)
    w, d, a = rng.uniform(4, 20), rng.uniform(4, 20), math.radians(rng.uniform(0, 180))
    signs = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    return [(cx + sx * w / 2 * math.cos(a) - sy * d / 2 * math.sin(a),
             cy + sx * w / 2 * math.sin(a) + sy * d / 2 * math.cos(a)) for sx, sy in signs]


def check_slabs(rng):
    frame, done = Plain(), 0
    for _ in range(CASES):
        hole = turned_rect(rng)
        rows = SR.RowWriter()
        m = rows.model("T")
        try:
            TH.slab_minus(rows, frame, *SLAB, -1.0, 0.0, [hole], finish=FINISH, model=m)
        except ValueError:
            continue
        parts = [rows.part(i) for i in range(1, rows.count() + 1)]
        got = sum(TH.area(TH.hull([(c[0], c[1]) for c in SR.corners(r)])) for r in parts)
        clipped = TH.clip_rect(list(hole), *SLAB)
        want = (SLAB[1] - SLAB[0]) * (SLAB[3] - SLAB[2]) - (TH.area(clipped) if clipped else 0)
        if abs(got - want) > 1e-6 * want:
            return False, f"slab less a hole: area {got} against {want}"
        for r in parts:
            if TH.overlap(TH.hull([(c[0], c[1]) for c in SR.corners(r)]), hole, TH.SNAP):
                return False, "a slab part over its hole"
        done += 1
    return done > CASES // 2, f"slab_minus covers the slab less a turned hole exactly, nothing over it ({done} cases)"


def check_overlap():
    a = [(0, 0), (2, 0), (2, 2), (0, 2)]
    cases = [([(1, 1), (3, 1), (3, 3), (1, 3)], True), ([(2, 0), (4, 0), (4, 2), (2, 2)], False),
             ([(3, 3), (4, 3), (4, 4)], False)]
    ok = all(TH.overlap(a, b, TH.SNAP) == want for b, want in cases)
    return ok, "overlap: crossing squares overlap, touching or apart ones don't"


def check_bands():
    diamond = [(10, 0), (12, 2), (10, 4), (8, 2)]
    got = TH.band_rects([diamond], 1.0, 1.5, 0.0)
    ok = len(got) == 1 and abs(got[0][0] - 8.5) < TOL and abs(got[0][1] - 11.5) < TOL
    return ok, f"band_rects: a diamond's u extent in a band {got}"


def check_route():
    blocks = [TH.rect_poly((10, 20, -28, -8)), TH.rect_poly((15, 25, 10, 28))]
    least, at = TH.route(0, 40, 0.5, 28, blocks)
    return abs(least - 18) < TOL, f"route: least free width {least} at u {at} (18 expected)"


def main():
    rng = random.Random(SEED)
    results = [check_slabs(rng), check_overlap(), check_bands(), check_route()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
