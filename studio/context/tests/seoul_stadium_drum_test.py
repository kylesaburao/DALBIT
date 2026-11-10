"""Offline test of the Seoul 2100 stadium's drum and concourse (seoul_stadium_drum.py), on the real plan core's ctx
(seoul_plan.Ctx over the archive) and rows writer.

Run from the repo root: python3 studio/context/tests/seoul_stadium_drum_test.py

It checks opening_spans() against dims (the exits inside the joints folded into them), the arch (arch(ctx): its
underside at the crown, just past the springs and off the arch, level at the crown from both sides, its springs
mirrored about the arrival's axis), probes the elevation-piece mapping (a tilted box and wedges in a facet's plane,
turned by yaw and roll) against the builder's own composition (seoul_rows.corners), builds the drum, runs its checks
(seoul_stadium_drum_checks, through seoul_stadium_drum.checks), prints the parts per model, and ends `ALL PASS` (exit
0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as drum  # noqa: E402

TOL = 1e-6           # studs: two corners this close are the same point
FINISH_FIELD = rows.FIELDS[rows.KEY_PARTS].index("finish")
PROBE_FACET = 7      # any facet: the probe's frame
PROBE_TILT = 20.0    # degrees: a slope steeper than the arch's
PROBE_SIZE = (1.5, 0.4, 0.0, 0.3)  # the probe's length, height, rho0, rho1 (archive metres)
SPRING_STEP = 0.05   # degrees past a spring, on the arch's side: just inside it
SPRING_TOL = 0.05    # metres: the underside that close past the spring is still at the spring's height
CROWN_STEP = 1e-3    # metres along the unrolled glazing line either side of the crown
EXITS_PER_JOINT = 2  # answer 91: the exits either side of a tower's bearing open into its joint
EXPECTED_KINDS = {drum.KIND_EXIT: len(dims.EXITS) - EXITS_PER_JOINT * len(dims.GALLERIES),
                  drum.KIND_JOINT: len(dims.GALLERIES), drum.KIND_ARRIVAL: 1}

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def _ctx() -> Any:
    objects, constants, _ = seoul_plan.load_archive()
    return seoul_plan.Ctx(objects, constants)


def test_spans(ctx: Any) -> None:
    spans = drum.opening_spans(ctx)
    kinds: dict[str, int] = {}
    for s in spans:
        kinds[s[drum.SPAN_KIND]] = kinds.get(s[drum.SPAN_KIND], 0) + 1
    check(kinds == EXPECTED_KINDS, "opening_spans: %s" % kinds)
    check([s[drum.SPAN_DEG] for s in spans] == sorted(s[drum.SPAN_DEG] for s in spans), "spans sorted by angle")
    ok = True
    for s in [s for s in spans if s[drum.SPAN_KIND] != drum.KIND_JOINT]:
        clear = dims.EXIT_CLEAR if s[drum.SPAN_KIND] == drum.KIND_EXIT else dims.GRAND_CLEAR
        half = clear / 2 + dims.OPENING_FRAME
        lateral = dims.GLAZING_R * math.sin(math.radians(s[drum.SPAN_A1] - s[drum.SPAN_DEG]))
        ok = ok and abs(s[drum.SPAN_HALF] - half) < TOL and abs(lateral - half) < TOL
        ok = ok and abs(s[drum.SPAN_DEG] - s[drum.SPAN_A0] - s[drum.SPAN_HALF_DEG]) < TOL
    check(ok, "each exit and the arrival stop clear / 2 + the frame across its axis on the glazing line")
    joint = [s for s in spans if s[drum.SPAN_KIND] == drum.KIND_JOINT]
    check(all(abs(s[drum.SPAN_HALF_DEG] - dims.JOINT_HALF_DEG) < SPRING_STEP and s[drum.SPAN_HEAD] == dims.JOINT_HEAD
              for s in joint), "each joint spans its half-angle %.4f deg either side of its bearing, head %.1f m" % (
                  dims.JOINT_HALF_DEG, dims.JOINT_HEAD))
    folded = [e[0] for e in dims.EXITS if e[0] not in {s[drum.SPAN_KEY] for s in spans}]
    check(len(folded) == EXITS_PER_JOINT * len(dims.GALLERIES), "the exits inside the joints: %s" % ", ".join(folded))


def test_arch(ctx: Any) -> None:
    spans = {s[drum.SPAN_KEY]: s for s in drum.opening_spans(ctx)}
    arch = drum.arch(ctx)
    crown = arch.underside(dims.ARRIVAL[1])
    check(crown is not None and abs(crown - dims.ARCH_CROWN_Z) < TOL, "the arch's crown over the arrival at %s m"
          % crown)
    level = [arch.z(arch.crown_u + side * CROWN_STEP) for side in (-1.0, 1.0)]
    check(all(abs(z - dims.ARCH_CROWN_Z) < TOL for z in level), "level at the crown from both sides: %s" % level)
    left = arch.underside(arch.spring_degs[0] + SPRING_STEP)
    right = arch.underside(arch.spring_degs[1] - SPRING_STEP)
    check(left is not None and right is not None and abs(left - dims.ARCH_SPRING_Z) < SPRING_TOL
          and abs(right - dims.ARCH_SPRING_Z) < SPRING_TOL, "just inside the springs at %.2f and %.2f deg: %s and %s m"
          % (arch.spring_degs[0], arch.spring_degs[1], left, right))
    halves = (arch.crown_u - arch.u0, arch.u1 - arch.crown_u)
    mirror = (arch.spring_degs[0] + arch.spring_degs[1]) / 2
    check(abs(halves[0] - halves[1]) < TOL and abs(mirror - dims.ARRIVAL[1]) < TOL,
          "the springs at %.3f and %.3f deg mirror about the arrival's axis at %.3f deg (half-spans %.6f and %.6f m)"
          % (arch.spring_degs[0], arch.spring_degs[1], dims.ARRIVAL[1], halves[0], halves[1]))
    outside = [arch.underside(spans[k][drum.SPAN_DEG]) for k in (drum.ARCH_FROM, drum.ARCH_TO)]
    check(outside == [None, None], "None over the arch towers' joints")
    check(drum.arch_underside(ctx, dims.ARRIVAL[1]) == crown, "arch_underside(ctx, deg) is the arch's")


def _plan_point(ctx: Any, fr: drum.Frame, s: float, z: float, rho: float) -> tuple[float, float, float]:
    x, y = fr.at(s, rho)
    px, py = ctx.xy(x, y)
    return (px, py, ctx.z(z))


def _same(actual: Sequence[Sequence[float]], expected: Sequence[Sequence[float]]) -> bool:
    if len(actual) != len(expected):
        return False
    return all(min(math.dist(e, a) for a in actual) < TOL for e in expected)


def test_probe(ctx: Any) -> None:
    w = ctx.rows()
    rec = drum.Record(w)
    fr = drum.Frame(PROBE_FACET, drum.R_IN)
    st = rec.style(drum.CHARCOAL, drum.PLAIN, drum.HOUSE_ID % (drum.H_BASE, 1), drum.C_BASE, 1)
    length, height, rho0, rho1 = PROBE_SIZE
    a = math.radians(PROBE_TILT)
    u, perp = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    c = (fr.length / 2, dims.CONCOURSE_CLEAR)
    i = drum._plane_rect(ctx, rec, fr, c, u, length, height, rho0, rho1, st)
    exp = [_plan_point(ctx, fr, c[0] + p * length / 2 * u[0] + q * height / 2 * perp[0],
                       c[1] + p * length / 2 * u[1] + q * height / 2 * perp[1], r)
           for p in (-1, 1) for q in (-1, 1) for r in (rho0, rho1)]
    check(_same(w.corners(i), exp), "a tilted box lands where its elevation rectangle says")
    tris = [(c, (c[0] + length * u[0], c[1] + length * u[1]), (c[0] + height * perp[0], c[1] + height * perp[1])),
            (c, (c[0] - length, c[1]), (c[0], c[1] - height)),
            (c, (c[0] + length, c[1]), (c[0], c[1] + height)),
            (c, (c[0] - length * u[0], c[1] - length * u[1]), (c[0] - height * perp[0], c[1] - height * perp[1]))]
    ok = True
    for corner, p_, q_ in tris:
        j = drum._plane_tri(ctx, rec, fr, corner, p_, q_, rho0, rho1, st)
        exp = [_plan_point(ctx, fr, pt[0], pt[1], r) for pt in (corner, p_, q_) for r in (rho0, rho1)]
        ok = ok and _same(w.corners(j), exp)
    check(ok, "wedges in every orientation land on their elevation triangles")


def test_build(ctx: Any) -> None:
    w = ctx.rows()
    out = drum.build(ctx, w, {})
    models = out[drum.RECORD_KEY][drum.RECORD_MODELS]
    check(len(models) == 2 * drum.SECTORS, "build records %d models" % len(models))
    rec, _ = drum.emit(ctx, ctx.rows())
    check(sum(rec.counts.values()) == w.count(), "build and the checks' rebuild agree: %d parts" % w.count())
    for name, n in sorted(rec.counts.items()):
        print("  %s %d parts" % (name, n))
    check(rec.lights == dims.RING_FACETS // drum.ROOF_LIGHT_EVERY, "%d soffit lights" % rec.lights)
    ox, oy = ctx.xy(0.0, 0.0)
    past = ctx.studs(drum.R_IN) + TOL   # a base part reaches past the glazing's inner face, where the roof stops
    base = [i for i in range(1, w.count() + 1) if w.part(i)[FINISH_FIELD] == drum.CHARCOAL
            and max(math.hypot(p[0] - ox, p[1] - oy) for p in w.corners(i)) > past]
    top = max(max(p[2] for p in w.corners(i)) for i in base)
    check(len(base) > 0 and abs(top - ctx.z(dims.CONCOURSE_ROOF_TOP)) < TOL,
          "the Charcoal base built (%d parts), up to the concourse roof's top (%.2f studs)" % (len(base), top))
    for passed, msg in drum.checks(ctx, {}):
        check(passed, msg)


def main() -> int:
    ctx = _ctx()
    test_spans(ctx)
    test_arch(ctx)
    test_probe(ctx)
    test_build(ctx)
    failed = [m for ok, m in results if not ok]
    if len(failed) > 0:
        print("%d FAIL" % len(failed))
        for m in failed:
            print("FAIL %s" % m)
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
