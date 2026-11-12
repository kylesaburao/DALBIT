#!/usr/bin/env python3
"""The tower kit's planter (studio/context/seoul_towerkit_planter.py) on its two callers' shapes: SKY GATE's planted
ledge, 325 x 220 (brief 60 item 8), a solid bed; and a collar-top terrace, a 25-wide ring (Kit.SeoulTowerKit's
COLLAR_PROUD) in from a 585 x 455 outline chamfered 15% (GUST's chamfer, brief 60 item 6). Each check names the
failure it catches.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_planter_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Optional

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_planter as P  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_layout as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

TOL = 1e-6                    # studs: float agreement (the writer's rows, unrounded)
AREA_TOL = 1e-4               # square studs: two footprints sharing less than this share no area
CENTRE = (40.0, -25.0)        # off the origin, turned, so nothing leans on axes
TURN = 20.0
Z = 130.0                     # the lawn's top
LEDGE_WD = (325.0, 220.0)     # brief 60 item 8: SKY GATE's planted ledge
TERRACE_WD = (585.0, 455.0)   # the collar-top terrace's outline
CHAMFER = 0.15                # brief 60 item 6: GUST's chamfer
_P = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}
_COMPONENT = SR.FIELDS[SR.KEY_META].index("component")


class Built:
    def __init__(self, outline: F.Outline, depth: float) -> None:
        self.outline, self.depth = outline, depth
        self.rows = SR.RowWriter()
        self.sink = SK.Sink(self.rows, TR.HouseIds(), 0, "Planter", SR.STREAM_ATOMIC)
        self.parts = P.planter(self.sink, outline, Z, depth=depth)
        metas = self.rows.decoded()[SR.KEY_META]
        self.role = {i: metas[self.rows.part(i)[_P["meta"]] - 1][_COMPONENT] for i in self.parts}
        self.inner: Optional[F.Outline] = None if depth >= P.least_width(outline) / 2 else \
            tuple(TL.inset(list(outline), depth))

    def of(self, role: str) -> list[int]:
        return [i for i in self.parts if self.role[i] == role]

    def zs(self, i: int) -> tuple[float, float]:
        zs = [p[2] for p in self.rows.corners(i)]
        return min(zs), max(zs)

    def footprint(self, i: int) -> list[tuple[float, float]]:
        return hull([(p[0], p[1]) for p in self.rows.corners(i)])


def ledge() -> Built:
    return Built(F.chamfered(CENTRE, LEDGE_WD[0], LEDGE_WD[1], 0.0, TURN).points, LEDGE_WD[1])


def terrace() -> Built:
    return Built(F.chamfered(CENTRE, TERRACE_WD[0], TERRACE_WD[1], CHAMFER, TURN).points, V.COLLAR_PROUD)


# ---------------------------------------------------------------------------------------------------- plan geometry
def hull(pts: list[tuple[float, float]]) -> list[tuple[float, float]]:
    pts = sorted(set((round(x, 9), round(y, 9)) for x, y in pts))

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower: list[tuple[float, float]] = []
    upper: list[tuple[float, float]] = []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def area(poly) -> float:
    return sum(poly[k][0] * poly[(k + 1) % len(poly)][1] - poly[(k + 1) % len(poly)][0] * poly[k][1]
               for k in range(len(poly))) / 2


def shared(a, b) -> float:
    poly = list(a)
    for k in range(len(b)):
        p, q = b[k], b[(k + 1) % len(b)]
        out = []
        for m in range(len(poly)):
            u, w = poly[m], poly[(m + 1) % len(poly)]
            su = (q[0] - p[0]) * (u[1] - p[1]) - (q[1] - p[1]) * (u[0] - p[0])
            sw = (q[0] - p[0]) * (w[1] - p[1]) - (q[1] - p[1]) * (w[0] - p[0])
            if su >= 0:
                out.append(u)
            if (su >= 0) != (sw >= 0):
                t = su / (su - sw)
                out.append((u[0] + (w[0] - u[0]) * t, u[1] + (w[1] - u[1]) * t))
        poly = out
        if len(poly) < 3:
            return 0.0
    return abs(area(poly))


def inside(rings, p, margin: float = TOL) -> bool:
    """p inside the region (even-odd), or within margin of its edge."""
    if TL.contains(rings, p):
        return True
    return min(TL.seg_dist(p, r[k], r[(k + 1) % len(r)]) for r in rings for k in range(len(r))) <= margin


# ---------------------------------------------------------------------------------------------------- checks
def check_no_overlaps(b: Built) -> tuple[bool, str]:
    """Catches two parts sharing volume: plates whose bands overlap, a lawn sunk into the stone, shrubs in each other
    or in the lawn."""
    for n, i in enumerate(b.parts):
        zi, fi = b.zs(i), b.footprint(i)
        for j in b.parts[n + 1:]:
            zj = b.zs(j)
            if min(zi[1], zj[1]) - max(zi[0], zj[0]) > TOL and shared(fi, b.footprint(j)) > AREA_TOL:
                return False, "parts %d (%s) and %d (%s) overlap" % (i, b.role[i], j, b.role[j])
    return True, "%d parts, none sharing volume" % len(b.parts)


def check_layers(b: Built) -> tuple[bool, str]:
    """Catches a floating or buried layer: the lawn's top off z, the stone's foot not PLANTER_H below it, the lawn not
    on the stone's top, a shrub not on the lawn; or a part of the wrong finish."""
    want = {P.ROLE_STONE: ((Z - V.PLANTER_H, Z - V.LAWN_H), V.STONE),
            P.ROLE_LAWN: ((Z - V.LAWN_H, Z), V.LAWN),
            P.ROLE_SHRUB: ((Z, Z + V.SHRUB_H), V.FOLIAGE)}
    for i in b.parts:
        (lo, hi), finish = want[b.role[i]]
        got = b.zs(i)
        if abs(got[0] - lo) > TOL or abs(got[1] - hi) > TOL or b.rows.part(i)[_P["finish"]] != finish:
            return False, "part %d (%s) spans %r, finish %r" % (i, b.role[i], got, b.rows.part(i)[_P["finish"]])
    return True, "lawn's top at z on the stone, the stone PLANTER_H tall with it, shrubs on the lawn"


def check_on_the_stone(b: Built) -> tuple[bool, str]:
    """Catches a part hanging past what's under it: stone past the bed (or into a ring's hole), lawn past the stone
    or over its rim, a shrub off the lawn; and stone or lawn not covering its whole region (a hole in the bed)."""
    bed = [list(b.outline)] + ([] if b.inner is None else [list(b.inner)])
    lawn = [TL.inset(list(b.outline), V.LAWN_INSET)] + \
        ([] if b.inner is None else [TL.inset(list(b.inner), -V.LAWN_INSET)])
    for role, region in ((P.ROLE_STONE, bed), (P.ROLE_LAWN, bed), (P.ROLE_SHRUB, lawn)):
        for i in b.of(role):
            if not all(inside(region, p) for p in b.footprint(i)):
                return False, "part %d (%s) reaches past what it stands on" % (i, role)
    for role, region in ((P.ROLE_STONE, bed), (P.ROLE_LAWN, lawn)):
        want = sum(abs(area(r)) * (1 if k == 0 else -1) for k, r in enumerate(region))
        got = sum(abs(area(b.footprint(i))) for i in b.of(role))
        if abs(got - want) > want * TOL:
            return False, "%s covers %.3f of its %.3f" % (role, got, want)
    return True, "stone fills the bed, lawn on the stone inside its rim, shrubs on the lawn"


def check_flags(b: Built) -> tuple[bool, str]:
    """Catches a planter part left unlocked: planting locks as the stone does (docs/ops/gates.md "Structural lock"),
    so every stone, lawn and shrub row carries seoul_rows.FLAG_STRUCTURAL, the shrubs decor too."""
    for i in b.parts:
        flags = b.rows.part(i)[_P["flags"]]
        if SR.FLAG_STRUCTURAL not in flags or (b.role[i] == P.ROLE_SHRUB and SR.FLAG_DECOR not in flags):
            return False, "part %d (%s) carries flags %r" % (i, b.role[i], flags)
    return True, "every stone, lawn and shrub part locked (%d)" % len(b.parts)


def check_shrub_rows(b: Built, rows: int) -> tuple[bool, str]:
    """Catches a bed with the wrong number of shrubs (SHRUBS in each row: one row on a solid bed, one per side on a
    ring)."""
    n = len(b.of(P.ROLE_SHRUB))
    return n == rows * V.SHRUBS, "%d shrubs in %d rows" % (n, rows)


def check_refusals() -> tuple[bool, str]:
    """Catches a bed built anyway where the depth loses a side without filling the outline, an outline that isn't
    convex, or a non-positive depth."""
    rect = F.chamfered(CENTRE, LEDGE_WD[0], LEDGE_WD[1], 0.0, TURN).points
    dent = (rect[0], rect[1], CENTRE, rect[2], rect[3])
    rows = SR.RowWriter()
    sink = SK.Sink(rows, TR.HouseIds(), 0, "Planter", SR.STREAM_ATOMIC)
    for outline, depth in ((rect, LEDGE_WD[1] / 2 - V.MIN_SIZE / 4), (dent, V.COLLAR_PROUD), (rect, 0.0)):
        try:
            P.planter(sink, outline, Z, depth=depth)
        except ValueError:
            continue
        return False, "depth %r on %d points built %d parts" % (depth, len(outline), rows.count())
    return rows.count() == 0, "a part-lost ring, a dented outline and a zero depth refused"


def main() -> int:
    ledge_b, terrace_b = ledge(), terrace()
    results = []
    for label, b, rows in (("ledge", ledge_b, 1), ("terrace", terrace_b, len(terrace_b.outline))):
        for check in (check_no_overlaps, check_layers, check_on_the_stone, check_flags):
            results.append((label, check.__name__, check(b)))
        results.append((label, check_shrub_rows.__name__, check_shrub_rows(b, rows)))
    results.append(("both", check_refusals.__name__, check_refusals()))
    fails = 0
    for label, name, (ok, msg) in results:
        fails += 0 if ok else 1
        print("%s %s (%s): %s" % ("PASS" if ok else "FAIL", name, label, msg))
    print("INFO parts: the 325 x 220 ledge %d; the 25-wide ring round 585 x 455 chamfered %r: %d"
          % (len(ledge_b.parts), CHAMFER, len(terrace_b.parts)))
    print("ALL PASS" if fails == 0 else "%d FAILED" % fails)
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
