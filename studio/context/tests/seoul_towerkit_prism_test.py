#!/usr/bin/env python3
"""The shared tower kit's plan prisms (studio/context/seoul_towerkit_prism.py). Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_prism_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import sys
from pathlib import Path

TESTS = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS.parent))
sys.path.insert(0, str(TESTS))
import seoul_towerkit_eave_test as G  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_prism as P  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

TOL = 1e-6                      # studs: float agreement
RECT = ((0.0, 0.0), (40.0, 0.0), (40.0, 10.0), (0.0, 10.0))
SLANT = ((15.0, -1.0), (25.0, -1.0), (22.0, 11.0), (18.0, 11.0))   # an opening's quad, its sides leaning
META = 1


def area(poly):
    return abs(F.signed_area(tuple(poly)))


def clipped(z0=2.0, z1=8.0):
    solid = P.Solid(RECT, 0.0, 10.0, V.STONE, META)
    return P.clip([solid], [P.Region(P.ccw(SLANT), z0, z1)])


def check_area():
    """Catches a clip that loses or doubles stone: between the region's heights the pieces cover the rectangle less
    the region; above and below it the rectangle stays whole."""
    out = clipped()
    mid = [s for s in out if s.z0 == 2.0 and s.z1 == 8.0]
    whole = [s for s in out if s.poly == RECT]
    # the quad's width falls linearly from 10 at y -1 to 4 at y 11: inside the rectangle (y 0..10) it covers 70
    want = area(RECT) - 70.0
    got = sum(area(s.poly) for s in mid)
    ok = len(whole) == 2 and abs(got - want) <= 1e-6 * area(RECT)
    return ok, f"between the region's heights {got:.6f} of {want:.6f} left; whole above and below: {len(whole)}"


def check_untouched():
    """Catches a solid the region doesn't reach (beside it, or above it) cut anyway."""
    solid = P.Solid(RECT, 0.0, 10.0, V.STONE, META)
    beside = P.clip([solid], [P.Region(((50.0, 0.0), (60.0, 0.0), (60.0, 10.0), (50.0, 10.0)), 0.0, 10.0)])
    above = P.clip([solid], [P.Region(P.ccw(SLANT), 10.0, 20.0)])
    touching = P.clip([solid], [P.Region(((40.0, 0.0), (50.0, 0.0), (50.0, 10.0), (40.0, 10.0)), 0.0, 10.0)])
    ok = beside == [solid] and above == [solid] and touching == [solid]
    return ok, "a region beside, above or only touching leaves the solid whole"


def check_only():
    """Catches a clip limited to one Meta reaching the other solids."""
    a = P.Solid(RECT, 0.0, 10.0, V.STONE, META)
    b = P.Solid(RECT, 0.0, 10.0, V.STONE, META + 1)
    out = P.clip([a, b], [P.Region(P.ccw(SLANT), 0.0, 10.0)], only=META + 1)
    return a in out and b not in out, "only the given Meta's solids are cut"


def check_write():
    """Catches a written solid whose footprint read back from its rows isn't its plan (a rectangle one box, the slanted
    pieces as wedges), or a part outside its heights."""
    rows, sink, _ = G.fresh()
    parts = []
    for s in clipped():
        parts += P.write(sink, V.PIECE_COLLAR, s, flags=V.LOCKED)
    rects = [s for s in clipped() if len(s.poly) == 4]
    foot = 0.0
    for i in parts:
        for n, pts in G.part_faces(rows.part(i)):
            if n[2] < -1 + G.TOL and all(abs(p[2] - 0.0) <= G.TOL for p in pts):
                foot += G.polygon_area(pts)
    zs = [c[2] for i in parts for c in rows.corners(i)]
    ok = abs(foot - area(RECT)) <= 1e-6 * area(RECT) and min(zs) >= -TOL and max(zs) <= 10.0 + TOL
    return ok and len(rects) > 0, f"{len(parts)} parts, footprint {foot:.6f} of {area(RECT)}"


def main():
    results = [check_area(), check_untouched(), check_only(), check_write()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
