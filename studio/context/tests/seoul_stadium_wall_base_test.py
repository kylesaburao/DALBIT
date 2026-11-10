"""Offline test of the stadium drum's fluted base (seoul_stadium_wall_base.py, brief 56 items 49 and 50), on the real
plan core's ctx and rows writer.

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_base_test.py

It builds the drum (which builds the base) and checks:
- every base and base-core part is Charcoal;
- on a full bay off the arch, the panel's ribs reach the glazing's outer face, the back slab stops flute_d short of
  it, and the grooves between the ribs are flute_w wide (a bay at a grade pier loses its half rib there);
- the lit grooves: LIT_GROOVES of them on every full bay off the arch, each in the panel's heights, the line's width
  across, LINE_T proud of the groove's back, its whole groove outside every opening's span;
- under the arch, every base part stops LINE_T under the arch's underside.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as drum  # noqa: E402
import seoul_stadium_wall_base as base  # noqa: E402
import seoul_stadium_wall_lines as lines  # noqa: E402

TOL = 1e-4           # studs
P = rows.FIELDS[rows.KEY_PARTS]
F_FINISH, F_META = P.index("finish"), P.index("meta")
M_COMPONENT = rows.FIELDS[rows.KEY_META].index("component")

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


class Facet:
    """Facet k's frame in plan studs: a part corner's place along the chord and its apothem."""

    def __init__(self, ctx: Any, k: int):
        self.ctx = ctx
        self.o = ctx.xy(0.0, 0.0)
        fr = drum.Frame(k, drum.R_IN)
        p0, p1 = ctx.xy(*fr.at(0.0, 0.0)), ctx.xy(*fr.at(1.0, 0.0))
        self.p0 = p0
        self.t = (p1[0] - p0[0], p1[1] - p0[1])
        n = math.hypot(*self.t)
        self.t = (self.t[0] / n, self.t[1] / n)
        mid = ctx.xy(*drum.polar(1.0, drum.theta(k) + drum.FACET_DEG / 2))
        n = math.hypot(mid[0] - self.o[0], mid[1] - self.o[1])
        self.n = ((mid[0] - self.o[0]) / n, (mid[1] - self.o[1]) / n)

    def s(self, p: Any) -> float:
        return (p[0] - self.p0[0]) * self.t[0] + (p[1] - self.p0[1]) * self.t[1]

    def a(self, p: Any) -> float:
        return (p[0] - self.o[0]) * self.n[0] + (p[1] - self.o[1]) * self.n[1]


def _base_parts(w: Any) -> list[int]:
    dec = w.decoded()
    metas = dec[rows.KEY_META]
    return [i for i, p in enumerate(dec[rows.KEY_PARTS], start=1)
            if metas[p[F_META] - 1][M_COMPONENT] in (drum.C_BASE, drum.C_BASE_CORE)]


def _facet_of_part(ctx: Any, w: Any, i: int) -> int:
    pts = w.corners(i)
    o = ctx.xy(0.0, 0.0)
    cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
    return drum.facet_of(math.degrees(math.atan2(cy - o[1], cx - o[0])) + drum.QUARTER_TURN)


def test_flutes(ctx: Any, w: Any, rec: drum.Record, plan: drum.Plan, parts: list[int]) -> None:
    full = sorted(k for k in rec.full if plan.arch.line(k) is None)
    k = full[0]
    f = Facet(ctx, k)
    z0, z1 = ctx.z(plan.shoe_top), ctx.z(dims.CONCOURSE_CLEAR)
    outer = ctx.studs(drum.R_OUT * math.cos(drum.HALF_FACET))
    panel = [i for i in parts if _facet_of_part(ctx, w, i) == k
             and abs(min(p[2] for p in w.corners(i)) - z0) < TOL and abs(max(p[2] for p in w.corners(i)) - z1) < TOL]
    ribs = sorted((min(f.s(p) for p in w.corners(i)), max(f.s(p) for p in w.corners(i))) for i in panel
                  if abs(max(f.a(p) for p in w.corners(i)) - outer) < TOL)
    backs = [i for i in panel if abs(max(f.a(p) for p in w.corners(i)) - (outer - ctx.studs(base.flute_d()))) < TOL]
    gaps = [b[0] - a[1] for a, b in zip(ribs, ribs[1:])]
    want = ctx.studs(base.flute_w(ctx))
    # a bay at a grade pier loses the half rib its pier stands on, so it shows one groove less between ribs
    check(len(backs) > 0 and len(gaps) >= base.FLUTES_PER_BAY - 1 and all(abs(g - want) < TOL for g in gaps),
          "bay %d: %d back slab and %d ribs to the outer face, grooves %s studs (want %.3f)" % (
              k, len(backs), len(ribs), ", ".join("%.3f" % g for g in gaps), want))


def test_grooves(ctx: Any, plan: drum.Plan, rec: drum.Record) -> None:
    grooves = base.lit_grooves(ctx, plan)
    per: dict[int, int] = {}
    for g in grooves:
        per[g.k] = per.get(g.k, 0) + 1
    full = [k for k in rec.full if plan.arch.line(k) is None]
    check(all(per.get(k) == len(base.LIT_GROOVES) for k in full), "%d lit grooves, %d on each of the %d full bays "
          "off the arch" % (len(grooves), len(base.LIT_GROOVES), len(full)))
    per = ctx.studs(1.0)
    sized = all(abs((g.s1 - g.s0) * per - lines.LINE_W) < TOL and abs((g.rho1 - g.rho0) * per - lines.LINE_T) < TOL
                and abs(g.rho0 - (drum.T_EFF - base.flute_d())) < TOL and abs(g.z0 - plan.shoe_top) < TOL
                and g.z1 <= dims.CONCOURSE_CLEAR + TOL for g in grooves)
    check(sized, "each lit groove's line is LINE_W across, LINE_T proud of the groove's back, in the panel")
    half = base.flute_w(ctx) / 2
    bad = []
    for g in grooves:
        fr = drum.Frame(g.k, drum.R_IN)
        mid = (g.s0 + g.s1) / 2
        room = drum.allowed(fr, drum.T_EFF - base.flute_d(), drum.T_EFF, mid - half, mid + half, plan.glazing_keep)
        if room != [(mid - half, mid + half)]:
            bad.append(g.k)
    check(len(bad) == 0, "no lit groove reaches an opening's span (%s)" % bad[:5])


def test_arch(ctx: Any, w: Any, plan: drum.Plan, parts: list[int]) -> None:
    drop = lines.LINE_T
    o = ctx.xy(0.0, 0.0)
    worst = -math.inf
    for i in parts:
        for p in w.corners(i):
            x, y = (o[1] - p[1]) / ctx.studs(1.0), (p[0] - o[0]) / ctx.studs(1.0)
            under = plan.arch.at((x, y))
            if under is not None:
                worst = max(worst, p[2] - (ctx.z(under) - drop))
    check(worst <= TOL, "under the arch the base stops LINE_T under the underside (closest %.4f studs)" % -worst)


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    w = ctx.rows()
    rec, plan = drum.emit(ctx, w)
    parts = _base_parts(w)
    check(len(parts) > 0 and all(w.part(i)[F_FINISH] == base.CHARCOAL for i in parts),
          "every base and core part is Charcoal (%d)" % len(parts))
    test_flutes(ctx, w, rec, plan, parts)
    test_grooves(ctx, plan, rec)
    test_arch(ctx, w, plan, parts)
    failed = [m for ok, m in results if not ok]
    if len(failed) > 0:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
