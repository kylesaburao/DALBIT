"""Offline test of the Seoul 2100 stadium's drum and concourse (seoul_stadium_drum.py), on the real plan core's ctx
(seoul_plan.Ctx over the archive) and rows writer.

Run from the repo root: python3 studio/context/tests/seoul_stadium_drum_test.py

It checks opening_spans() against dims, probes the elevation-piece mapping (a tilted box and wedges in a facet's
plane, turned by yaw and roll) against the builder's own composition (seoul_rows.corners), builds the drum, runs the
module's checks, prints the parts per model, and ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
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
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as drum  # noqa: E402

TOL = 1e-6           # studs: two corners this close are the same point
PROBE_FACET = 7      # any facet: the probe's frame
PROBE_TILT = 20.0    # degrees: a slope steeper than the arch's
PROBE_SIZE = (1.5, 0.4, 0.0, 0.3)  # the probe's length, height, rho0, rho1 (archive metres)
EXPECTED_KINDS = {drum.KIND_EXIT: len(dims.EXITS), drum.KIND_GALLERY: len(dims.GALLERIES), drum.KIND_ARRIVAL: 1}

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
    for s in spans:
        clear = dims.EXIT_CLEAR if s[drum.SPAN_KIND] == drum.KIND_EXIT else dims.GRAND_CLEAR
        half = clear / 2 + dims.OPENING_FRAME
        lateral = dims.GLAZING_R * math.sin(math.radians(s[drum.SPAN_A1] - s[drum.SPAN_DEG]))
        ok = ok and abs(s[drum.SPAN_HALF] - half) < TOL and abs(lateral - half) < TOL
        ok = ok and abs(s[drum.SPAN_DEG] - s[drum.SPAN_A0] - s[drum.SPAN_HALF_DEG]) < TOL
    check(ok, "each span stops clear / 2 + the frame across its axis on the glazing line")
    gallery = [s for s in spans if s[drum.SPAN_KIND] == drum.KIND_GALLERY]
    check(all(s[drum.SPAN_WIDTH] == dims.GALLERY_WALL_OUTER and s[drum.SPAN_HEAD] == dims.GALLERY_HEAD
              for s in gallery), "galleries keep dims.GALLERY_WALL_OUTER clear outside, head dims.GALLERY_HEAD")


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
    st = rec.style(drum.STAINLESS, drum.PLAIN, drum.HOUSE_ID % (drum.H_ARCH, 1), drum.C_ARCH_BAND, 1)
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
    rec, _ = drum._emit(ctx, ctx.rows())
    check(sum(rec.counts.values()) == w.count(), "build and the checks' rebuild agree: %d parts" % w.count())
    for name, n in sorted(rec.counts.items()):
        print("  %s %d parts" % (name, n))
    check(len(rec.band) > 0 and rec.lights == dims.RING_FACETS // drum.ROOF_LIGHT_EVERY,
          "the arch band built (%d parts) and %d soffit lights" % (len(rec.band), rec.lights))
    for passed, msg in drum.checks(ctx, {}):
        check(passed, msg)


def main() -> int:
    ctx = _ctx()
    test_spans(ctx)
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
